using System.Net;
using System.Net.Http;
using System.Text;
using System.Text.Json;
using RMConnect.Core.Models;
using RMConnect.Core.Services;
using Xunit;

namespace RMConnect.Tests;

public sealed class BrowserBridgeTests
{
    [Fact]
    public void DeepLinkParsesNewAndLegacySchemesCleanly()
    {
        var req = RMDeepLink.Parse("rmconnect://grab?url=https%3A%2F%2Fvimeo.com%2F12345&preset=1080p&autostart=0&title=Test%20Clip");
        Assert.NotNull(req);
        Assert.Equal("https://vimeo.com/12345", req!.Url);
        Assert.Equal(FormatPreset.Hd1080, req.Preset);
        Assert.False(req.AutoStart);
        Assert.Equal(BrowserGrabAction.Preview, req.ResolvedAction);
        Assert.Equal("Test Clip", req.PageTitle);

        var thumb = RMDeepLink.Parse("rmconnect://grab?url=https%3A%2F%2Fvimeo.com%2F12345&action=thumbnail");
        Assert.NotNull(thumb);
        Assert.Equal(BrowserGrabAction.Thumbnail, thumb!.ResolvedAction);
        Assert.True(thumb.AutoStart);

        var legacy = RMDeepLink.Parse("izzvideo://grab?url=https%3A%2F%2Fyoutube.com%2Fwatch%3Fv%3D123&preset=prores");
        Assert.NotNull(legacy);
        Assert.Equal(FormatPreset.ProResMOV, legacy!.Preset);

        var legacy2 = RMDeepLink.Parse("editsgrab://grab?url=https%3A%2F%2Fyoutube.com%2Fwatch%3Fv%3D123&preset=1080p");
        Assert.NotNull(legacy2);
        Assert.Equal(FormatPreset.Hd1080, legacy2!.Preset);
    }

    [Fact]
    public void NetscapeCookieWriterSanitizesTabsAndNewlines()
    {
        var (content, count) = NetscapeCookieWriter.Format(new[]
        {
            new BrowserCookieItem
            {
                Domain = ".instagram.com\r\n",
                Path = "/\t",
                Secure = true,
                ExpirationDate = 1893456000,
                Name = "sessionid\n",
                Value = "secret\tval\r",
                HttpOnly = true
            }
        });

        Assert.Equal(1, count);
        Assert.Contains("#HttpOnly_.instagram.com\tTRUE\t/\tTRUE\t1893456000\tsessionid\tsecretval", content);
    }

    [Theory]
    [InlineData(null, true)]
    [InlineData("chrome-extension://abcdefghijklmnop", true)]
    [InlineData("moz-extension://1234-5678", true)]
    [InlineData("http://127.0.0.1:8080", true)]
    [InlineData("https://evil.example.com", false)]
    public void OriginPolicyRestrictsExternalOrigins(string? origin, bool expected)
    {
        Assert.Equal(expected, LocalBridgeOriginPolicy.IsAllowedOrigin(origin));
    }

    [Fact]
    public void ServiceRunsSilentConnectVideoByDefaultAndPointsToRmInstagram()
    {
        var tempSettings = Path.Combine(Path.GetTempPath(), $"rmconnect-test-{Guid.NewGuid():N}.json");
        try
        {
            using var svc = new YTDLPService(
                new ToolPaths("nonexistent-ytdlp", "nonexistent-ffmpeg"),
                new HeadlessPlatformServices(),
                settingsFilePath: tempSettings,
                startBrowserBridge: false);

            Assert.False(svc.AutoBringToFrontOnGrab);
            Assert.True(svc.LaunchAtLogin);
            Assert.Equal(8, svc.Customization.ConcurrentFragments);
            Assert.False(svc.HasUnlockedCreatorGate);
            Assert.Equal("https://www.instagram.com/byrabbymia/", YTDLPService.CreatorInstagramUrl);

            svc.CompleteCreatorUnlock();
            Assert.True(svc.HasUnlockedCreatorGate);
            Assert.False(svc.IsWelcomeGatePresented);

            Assert.Equal(
                "https://i.ytimg.com/vi/jNQXAC9IVRw/hqdefault.jpg",
                QueuedGrabRequest.QuickThumbnailUrl("https://www.youtube.com/watch?v=jNQXAC9IVRw"));
            Assert.Equal(
                "YouTube",
                QueuedGrabRequest.QuickPlatformName("https://youtu.be/jNQXAC9IVRw"));
            Assert.Equal(
                "LinkedIn",
                QueuedGrabRequest.QuickPlatformName("https://www.linkedin.com/feed/update/urn:li:activity:7151241570371948544/"));

            svc.EnqueuePreparedItem(new QueuedGrabRequest(
                Guid.NewGuid(),
                "https://youtu.be/jNQXAC9IVRw",
                FormatPreset.Hd1080,
                "Extension"));
            svc.EnqueuePreparedItem(new QueuedGrabRequest(
                Guid.NewGuid(),
                "https://www.instagram.com/reel/C0123456/",
                FormatPreset.BestMP4,
                "RM Connect",
                pageTitle: "Second Reel"));

            Assert.Equal(2, svc.DownloadQueue.Count);
            svc.HandleQueueBridgeAction(new BridgeQueueActionRequest { Action = "moveUp", Id = svc.DownloadQueue[1].Id.ToString() });
            Assert.Equal("Second Reel", svc.DownloadQueue[0].PageTitle);

            var health = svc.CurrentBridgeHealth();
            Assert.Equal("3.2.0", health.Version);
            Assert.Equal(2, health.QueueCount);
            Assert.NotNull(health.QueueItems);
            Assert.Equal(2, health.QueueItems!.Count);
            Assert.Equal("https://i.ytimg.com/vi/jNQXAC9IVRw/hqdefault.jpg", health.QueueItems[1].ThumbnailUrl);

            var batch = svc.HandleBatchBridgeGrab(new BridgeBatchGrabRequest
            {
                Urls = new List<string>
                {
                    "https://www.linkedin.com/posts/demo-activity-7151241570371948544-abcd",
                    "https://youtu.be/dQw4w9WgXcQ"
                },
                PresetRaw = "hd1080"
            });
            Assert.True(batch.Ok);
            Assert.Equal(2, batch.AddedCount);

            var resp = svc.HandleIncomingBrowserGrab(new BrowserGrabRequest
            {
                Url = "https://youtube.com/watch?v=jNQXAC9IVRw",
                PresetRaw = "hd1080",
                AutoStart = false,
                BrowserName = "Chrome Extension"
            });

            Assert.True(resp.Ok);
            Assert.Equal("preview", resp.Action);
            Assert.Equal(FormatPreset.Hd1080, svc.SelectedPreset);

            var thumbResp = svc.HandleIncomingBrowserGrab(new BrowserGrabRequest
            {
                Url = "https://youtube.com/watch?v=jNQXAC9IVRw",
                PresetRaw = "bestMP4",
                ActionRaw = "thumbnail",
                BrowserName = "Chrome Extension"
            });

            Assert.True(thumbResp.Ok);
            Assert.Equal("thumbnail", thumbResp.Action);
        }
        finally
        {
            try { File.Delete(tempSettings); } catch { }
        }
    }

    [Fact]
    public void LinkedInFallbackResolverExtracts1080pAndBprGuidStreams()
    {
        Assert.True(LinkedInFallbackResolver.IsLinkedInUrl("https://www.linkedin.com/feed/update/urn:li:activity:7151241570371948544/"));
        Assert.True(LinkedInFallbackResolver.IsLinkedInUrl("https://lnkd.in/test123"));
        Assert.False(LinkedInFallbackResolver.IsLinkedInUrl("https://www.youtube.com/watch?v=123"));

        const string sampleHtml = """
        <html><head>
        <meta property="og:title" content="How We Shipped v3.2 | LinkedIn" />
        <meta property="og:image" content="https://media.licdn.com/dms/image/v2/sample/thumb.jpg?t=1&amp;e=2" />
        </head><body>
        <video data-sources="[{&quot;src&quot;:&quot;https://dms.licdn.com/playlist/vid/v2/abc/mp4-480p-30fp-crf28/0/170000?e=1&amp;t=a&quot;,&quot;type&quot;:&quot;video/mp4&quot;,&quot;data-bitrate&quot;:800000},{&quot;src&quot;:&quot;https://dms.licdn.com/playlist/vid/v2/abc/mp4-1080p-30fp-crf28/0/170000?e=1&amp;t=b&quot;,&quot;type&quot;:&quot;video/mp4&quot;,&quot;data-bitrate&quot;:4500000}]"></video>
        <code id="bpr-guid-1">{"progressiveStreams":[{"url":"https:\/\/dms.licdn.com\/playlist\/vid\/v2\/abc\/mp4-720p-30fp-crf28\/0\/170000?e=1\u0026t=c"}]}</code>
        </body></html>
        """;

        var resolved = LinkedInFallbackResolver.ParseFromHtml(
            sampleHtml,
            "https://www.linkedin.com/feed/update/urn:li:activity:7151241570371948544/");
        Assert.NotNull(resolved);
        Assert.Equal("How We Shipped v3.2", resolved!.Title);
        Assert.Contains("mp4-1080p", resolved.BestStreamUrl);
        Assert.Equal(3, resolved.AllStreamUrls.Count);
        Assert.True(YTDLPParser.IsDirectStreamOrOpaqueMediaUrl(resolved.BestStreamUrl));
        Assert.Equal("LinkedIn", YTDLPParser.NormalizePlatformName("LinkedIn"));
    }

    [Fact]
    public async Task LocalBridgeServerHandlesHealthGrabAndBlocksEvilOrigin()
    {
        using var server = new LocalBridgeServer(
            port: 0,
            healthProvider: () => Task.FromResult(new BridgeHealthResponse
            {
                Ok = true,
                App = "RM Connect",
                Version = "3.2.0",
                Port = 47921,
                Stage = "idle",
                YtDlpAvailable = true,
                FfmpegAvailable = true
            }),
            grabHandler: req => Task.FromResult(new BridgeGrabResponse
            {
                Ok = true,
                Accepted = true,
                Queued = false,
                Url = req.Url,
                Preset = (req.Preset ?? FormatPreset.BestMP4).WireValue(),
                Action = req.ResolvedAction.WireValue(),
                CookiesSynced = req.Cookies?.Count ?? 0,
                Message = "Started"
            })
        );

        var port = server.Start();
        Assert.True(port > 0);
        Assert.True(server.IsListening);

        using var client = new HttpClient();

        using var healthReq = new HttpRequestMessage(HttpMethod.Get, $"http://127.0.0.1:{port}/health");
        healthReq.Headers.Add("Origin", "chrome-extension://testext123");
        using var healthResp = await client.SendAsync(healthReq);
        Assert.Equal(HttpStatusCode.OK, healthResp.StatusCode);
        var healthJson = await healthResp.Content.ReadAsStringAsync();
        Assert.Contains("\"version\":\"3.2.0\"", healthJson);
        Assert.Equal("chrome-extension://testext123", healthResp.Headers.GetValues("Access-Control-Allow-Origin").First());

        using var evilReq = new HttpRequestMessage(HttpMethod.Get, $"http://127.0.0.1:{port}/health");
        evilReq.Headers.Add("Origin", "https://attacker.example.com");
        using var evilResp = await client.SendAsync(evilReq);
        Assert.Equal(HttpStatusCode.Forbidden, evilResp.StatusCode);

        var payload = JsonSerializer.Serialize(new
        {
            url = "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
            preset = "hd1080",
            autoStart = true,
            action = "thumbnail",
            pageTitle = "Sample Title"
        });
        using var grabReq = new HttpRequestMessage(HttpMethod.Post, $"http://127.0.0.1:{port}/grab")
        {
            Content = new StringContent(payload, Encoding.UTF8, "application/json")
        };
        grabReq.Headers.Add("Origin", "chrome-extension://testext123");
        using var grabResp = await client.SendAsync(grabReq);
        Assert.Equal(HttpStatusCode.OK, grabResp.StatusCode);
        var grabBody = await grabResp.Content.ReadAsStringAsync();
        Assert.Contains("\"accepted\":true", grabBody);
        Assert.Contains("\"action\":\"thumbnail\"", grabBody);
    }
}

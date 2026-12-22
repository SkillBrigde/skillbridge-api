using System.Net;
using System.Text;
using Amazon.S3;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using SkillBridge.Api.Common;
using SkillBridge.Modules.Learning;
using SkillBridge.Modules.Learning.Application;

namespace SkillBridge.Checks;

internal static class MinioChecks
{
    public static async Task RunAsync()
    {
        DotEnv.Load();
        var configuration = new ConfigurationBuilder().AddEnvironmentVariables().Build();
        var endpoint = configuration["MaterialStorage:Endpoint"];
        Program.Check(Uri.TryCreate(endpoint, UriKind.Absolute, out var uri) && uri.IsLoopback,
            "--minio only accepts a local MinIO endpoint.");
        var services = new ServiceCollection();
        services.AddSingleton<IConfiguration>(configuration);
        new LearningModule().AddServices(services, configuration);
        using var provider = services.BuildServiceProvider();
        var storage = provider.GetRequiredService<ILearningMaterialStore>();
        Program.Check(storage.Enabled, "Material storage is disabled.");

        var key = $"learning/materials/check-{Guid.NewGuid():N}";
        var bytes = Encoding.UTF8.GetBytes("SkillBridge local MinIO check");
        try
        {
            await storage.PutAsync(key, bytes, "text/plain", default);
            var downloaded = await storage.GetAsync(key, 1024, default);
            Program.Check(downloaded.SequenceEqual(bytes), "MinIO returned different bytes.");
        }
        finally
        {
            await storage.DeleteAsync(key, default);
        }

        try
        {
            await storage.GetAsync(key, 1024, default);
            throw new InvalidOperationException("MinIO object still exists after deletion.");
        }
        catch (AmazonS3Exception error) when (error.StatusCode == HttpStatusCode.NotFound) { }
        Console.WriteLine("PASS: private local MinIO Put/Get/Delete with the API's restricted credentials.");
    }
}

using Amazon.Runtime;
using Amazon.S3;
using Amazon.S3.Model;
using Microsoft.Extensions.Configuration;
using SkillBridge.Modules.Learning.Application;

namespace SkillBridge.Modules.Learning.Infrastructure;

internal sealed class S3LearningMaterialStore : ILearningMaterialStore, IDisposable
{
    private readonly IAmazonS3 client;
    private readonly string bucket;
    private readonly bool disablePayloadSigning;

    public bool Enabled => true;

    public S3LearningMaterialStore(IConfiguration configuration)
    {
        var section = configuration.GetSection("MaterialStorage");
        var endpoint = section["Endpoint"] ?? throw new InvalidOperationException("MaterialStorage:Endpoint is required.");
        bucket = section["Bucket"] ?? throw new InvalidOperationException("MaterialStorage:Bucket is required.");
        var accessKey = section["AccessKey"] ?? throw new InvalidOperationException("MaterialStorage:AccessKey is required.");
        var secretKey = section["SecretKey"] ?? throw new InvalidOperationException("MaterialStorage:SecretKey is required.");
        var region = section["Region"] ?? "us-east-1";
        if (!Uri.TryCreate(endpoint, UriKind.Absolute, out var uri) || uri.Scheme is not ("http" or "https") ||
            string.IsNullOrWhiteSpace(bucket) || string.IsNullOrWhiteSpace(accessKey) || string.IsNullOrWhiteSpace(secretKey))
            throw new InvalidOperationException("MaterialStorage configuration is invalid.");
        disablePayloadSigning = uri.Scheme == "https";
        client = new AmazonS3Client(new BasicAWSCredentials(accessKey, secretKey), new AmazonS3Config
        {
            ServiceURL = endpoint,
            AuthenticationRegion = region,
            ForcePathStyle = true
        });
    }

    public async Task PutAsync(string key, byte[] bytes, string contentType, CancellationToken ct)
    {
        using var stream = new MemoryStream(bytes, writable: false);
        await client.PutObjectAsync(new PutObjectRequest
        {
            BucketName = bucket,
            Key = key,
            InputStream = stream,
            ContentType = contentType,
            DisablePayloadSigning = disablePayloadSigning,
            DisableDefaultChecksumValidation = true
        }, ct);
    }

    public async Task<byte[]> GetAsync(string key, int maxBytes, CancellationToken ct)
    {
        using var response = await client.GetObjectAsync(bucket, key, ct);
        if (response.ContentLength is < 1 or > int.MaxValue || response.ContentLength > maxBytes)
            throw new InvalidDataException("Stored material has an invalid size.");
        using var buffer = new MemoryStream();
        var chunk = new byte[65536];
        int read;
        while ((read = await response.ResponseStream.ReadAsync(chunk, ct)) > 0)
        {
            if (buffer.Length + read > maxBytes) throw new InvalidDataException("Stored material exceeds its size limit.");
            buffer.Write(chunk, 0, read);
        }
        return buffer.ToArray();
    }

    public Task DeleteAsync(string key, CancellationToken ct) => client.DeleteObjectAsync(bucket, key, ct);

    public void Dispose() => client.Dispose();
}

internal sealed class DatabaseLearningMaterialStore : ILearningMaterialStore
{
    public bool Enabled => false;
    public Task PutAsync(string key, byte[] bytes, string contentType, CancellationToken ct) => throw new InvalidOperationException("Material storage is disabled.");
    public Task<byte[]> GetAsync(string key, int maxBytes, CancellationToken ct) => throw new InvalidOperationException("Material storage is disabled.");
    public Task DeleteAsync(string key, CancellationToken ct) => throw new InvalidOperationException("Material storage is disabled.");
}

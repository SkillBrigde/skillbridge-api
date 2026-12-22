namespace SkillBridge.Modules.Learning.Application;

// The API owns authorization and validation; this adapter only stores private bytes.
public interface ILearningMaterialStore
{
    bool Enabled { get; }
    Task PutAsync(string key, byte[] bytes, string contentType, CancellationToken ct);
    Task<byte[]> GetAsync(string key, int maxBytes, CancellationToken ct);
    Task DeleteAsync(string key, CancellationToken ct);
}

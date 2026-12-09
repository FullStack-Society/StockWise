using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text.Json;
using System.IO;

namespace StockWise.Desktop.Services;

internal sealed record RememberedSession(string Email, string AccessToken, DateTimeOffset ExpiresAt);

internal static class RememberedSessionStore
{
    private static readonly string SessionPath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "StockWise",
        "desktop-session.dat");

    public static void Save(RememberedSession session)
    {
        var payload = JsonSerializer.SerializeToUtf8Bytes(session);
        var protectedPayload = Protect(payload);
        var directory = Path.GetDirectoryName(SessionPath)!;
        Directory.CreateDirectory(directory);
        var temporaryPath = SessionPath + ".tmp";
        File.WriteAllBytes(temporaryPath, protectedPayload);
        File.Move(temporaryPath, SessionPath, overwrite: true);
        CryptographicOperations.ZeroMemory(payload);
    }

    public static RememberedSession? Load()
    {
        if (!File.Exists(SessionPath)) return null;
        try
        {
            var payload = Unprotect(File.ReadAllBytes(SessionPath));
            try
            {
                var session = JsonSerializer.Deserialize<RememberedSession>(payload);
                if (session is null || string.IsNullOrWhiteSpace(session.Email)
                    || string.IsNullOrWhiteSpace(session.AccessToken)
                    || session.ExpiresAt <= DateTimeOffset.UtcNow)
                {
                    Clear();
                    return null;
                }
                return session;
            }
            finally
            {
                CryptographicOperations.ZeroMemory(payload);
            }
        }
        catch
        {
            Clear();
            return null;
        }
    }

    public static void Clear()
    {
        try
        {
            if (File.Exists(SessionPath)) File.Delete(SessionPath);
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private static byte[] Protect(byte[] value) => Transform(value, protect: true);
    private static byte[] Unprotect(byte[] value) => Transform(value, protect: false);

    private static byte[] Transform(byte[] value, bool protect)
    {
        var input = new DataBlob { Size = value.Length, Data = Marshal.AllocHGlobal(value.Length) };
        Marshal.Copy(value, 0, input.Data, value.Length);
        try
        {
            DataBlob output;
            var succeeded = protect
                ? CryptProtectData(ref input, "StockWise desktop session", IntPtr.Zero,
                    IntPtr.Zero, IntPtr.Zero, 0, out output)
                : CryptUnprotectData(ref input, IntPtr.Zero, IntPtr.Zero,
                    IntPtr.Zero, IntPtr.Zero, 0, out output);
            if (!succeeded) throw new CryptographicException(Marshal.GetLastWin32Error());
            try
            {
                var result = new byte[output.Size];
                Marshal.Copy(output.Data, result, 0, output.Size);
                return result;
            }
            finally
            {
                LocalFree(output.Data);
            }
        }
        finally
        {
            Marshal.FreeHGlobal(input.Data);
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct DataBlob
    {
        public int Size;
        public IntPtr Data;
    }

    [DllImport("Crypt32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CryptProtectData(
        ref DataBlob input, string description, IntPtr optionalEntropy,
        IntPtr reserved, IntPtr prompt, int flags, out DataBlob output);

    [DllImport("Crypt32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CryptUnprotectData(
        ref DataBlob input, IntPtr description, IntPtr optionalEntropy,
        IntPtr reserved, IntPtr prompt, int flags, out DataBlob output);

    [DllImport("Kernel32.dll")]
    private static extern IntPtr LocalFree(IntPtr memory);
}

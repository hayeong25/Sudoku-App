import java.io.IOException;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.security.CodeSigner;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.util.HashSet;
import java.util.HexFormat;
import java.util.Locale;
import java.util.jar.JarFile;

class VerifyUploadBundle {
    public static void main(String[] args) throws InterruptedException {
        if (args.length != 4) {
            System.err.println("Usage: java tools/VerifyUploadBundle.java <aab> <bundletool.jar> <app-id> <upload-certificate-sha256>");
            System.exit(2);
        }
        try {
            Path bundle = Path.of(args[0]).toRealPath();
            Path bundletool = Path.of(args[1]).toRealPath();
            byte[] fingerprint = HexFormat.of().parseHex(args[3].replaceAll("[:\\s]", ""));
            if (fingerprint.length != 32) {
                throw new IllegalArgumentException("The upload certificate SHA-256 must contain 64 hexadecimal digits.");
            }
            verifyEntries(bundle, fingerprint);
            String packageName = readPackageName(bundle, bundletool);
            if (!packageName.equals(args[2])) {
                throw new IOException("Expected application ID " + args[2] + " but found " + packageName);
            }
            System.out.println("Upload signature and application ID verified for " + packageName);
        } catch (IOException | GeneralSecurityException | IllegalArgumentException | SecurityException e) {
            System.err.println(e.getMessage());
            System.exit(1);
        }
    }

    private static void verifyEntries(Path bundle, byte[] fingerprint) throws IOException, GeneralSecurityException {
        MessageDigest sha256 = MessageDigest.getInstance("SHA-256");
        var names = new HashSet<String>();
        int checkedEntries = 0;
        try (var archive = new JarFile(bundle.toFile(), true)) {
            var manifest = archive.getManifest();
            if (manifest == null) throw new IOException("Signed bundle manifest is missing.");
            for (var section : manifest.getEntries().entrySet()) {
                boolean hasDigest = section.getValue().keySet().stream()
                    .anyMatch(key -> key.toString().toUpperCase(Locale.ROOT).endsWith("-DIGEST"));
                if (hasDigest && archive.getJarEntry(section.getKey()) == null) {
                    throw new IOException("Signed bundle entry is missing: " + section.getKey());
                }
            }
            var entries = archive.entries();
            while (entries.hasMoreElements()) {
                var entry = entries.nextElement();
                String name = entry.getName();
                if (!names.add(name)) {
                    throw new IOException("Duplicate bundle entry: " + name);
                }
                if (entry.isDirectory() || isSigningMetadata(name)) continue;
                try (var contents = archive.getInputStream(entry)) {
                    contents.transferTo(OutputStream.nullOutputStream());
                }
                CodeSigner[] signers = entry.getCodeSigners();
                if (signers == null || signers.length != 1) {
                    throw new IOException("Bundle entry must have exactly one verified signer: " + name);
                }
                var certificate = signers[0].getSignerCertPath().getCertificates().get(0);
                if (!MessageDigest.isEqual(sha256.digest(certificate.getEncoded()), fingerprint)) {
                    throw new IOException("Upload certificate SHA-256 differs from the expected fingerprint.");
                }
                checkedEntries++;
            }
        }
        if (checkedEntries == 0) throw new IOException("No signed bundle entries found.");
    }

    private static boolean isSigningMetadata(String name) {
        String path = name.toUpperCase(Locale.ROOT);
        if (!path.startsWith("META-INF/")) return false;
        String file = path.substring("META-INF/".length());
        return !file.contains("/") && (file.equals("MANIFEST.MF") || file.endsWith(".SF")
            || file.endsWith(".RSA") || file.endsWith(".DSA") || file.endsWith(".EC") || file.startsWith("SIG-"));
    }

    private static String readPackageName(Path bundle, Path bundletool) throws IOException, InterruptedException {
        String java = ProcessHandle.current().info().command().orElseThrow();
        Process process = new ProcessBuilder(java, "-jar", bundletool.toString(), "dump", "manifest",
            "--bundle=" + bundle, "--xpath=/manifest/@package").redirectError(ProcessBuilder.Redirect.INHERIT).start();
        String packageName;
        try (var output = process.getInputStream()) {
            packageName = new String(output.readAllBytes(), StandardCharsets.UTF_8).strip();
        }
        if (process.waitFor() != 0 || packageName.isEmpty()) {
            throw new IOException("Could not read the application ID from the bundle manifest.");
        }
        return packageName;
    }
}

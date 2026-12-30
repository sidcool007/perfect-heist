import com.android.apksig.ApkSigner;
import com.android.apksig.ApkVerifier;
import java.io.File;
import java.io.FileInputStream;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.*;

/** Minimal apksigner CLI over the apksig library: `sign` and `verify`, the flags Godot passes. */
public class ApkSignerCli {
    static String val(String v) { return v.startsWith("pass:") ? v.substring(5) : v; }
    public static void main(String[] a) throws Exception {
        if (a.length > 0 && (a[0].equals("--version") || a[0].equals("version"))) { System.out.println("0.9"); return; }
        if (a.length == 0) { System.err.println("usage: sign|verify"); System.exit(2); }
        String cmd = a[0], ks = null, alias = null, pass = "", keyPass = null, out = null, in = null;
        for (int i = 1; i < a.length; i++) {
            switch (a[i]) {
                case "--ks": ks = a[++i]; break;
                case "--ks-key-alias": alias = a[++i]; break;
                case "--ks-pass": pass = val(a[++i]); break;
                case "--key-pass": keyPass = val(a[++i]); break;
                case "--out": out = a[++i]; break;
                case "--verbose": case "-v": case "--print-certs": break;
                case "--min-sdk-version": case "--max-sdk-version": i++; break;
                default: if (!a[i].startsWith("--")) in = a[i];
            }
        }
        if (cmd.equals("verify")) {
            ApkVerifier.Result r = new ApkVerifier.Builder(new File(in)).setMinCheckedPlatformVersion(24).build().verify();
            for (ApkVerifier.IssueWithParams e : r.getErrors()) System.err.println("ERROR: " + e);
            if (!r.isVerified()) System.exit(1);
            System.out.println("Verifies");
            System.out.println("Verified using v1 scheme (JAR signing): " + r.isVerifiedUsingV1Scheme());
            System.out.println("Verified using v2 scheme (APK Signature Scheme v2): " + r.isVerifiedUsingV2Scheme());
            return;
        }
        KeyStore store = KeyStore.getInstance(KeyStore.getDefaultType());
        try (FileInputStream f = new FileInputStream(ks)) { store.load(f, pass.toCharArray()); }
        if (alias == null) alias = store.aliases().nextElement();
        PrivateKey key = (PrivateKey) store.getKey(alias, (keyPass != null ? keyPass : pass).toCharArray());
        List<X509Certificate> chain = new ArrayList<>();
        for (java.security.cert.Certificate c : store.getCertificateChain(alias)) chain.add((X509Certificate) c);
        ApkSigner.SignerConfig cfg = new ApkSigner.SignerConfig.Builder("CERT", key, chain).build();
        File inFile = new File(in);
        File outFile = out != null ? new File(out) : File.createTempFile("signed", ".apk", inFile.getAbsoluteFile().getParentFile());
        new ApkSigner.Builder(Collections.singletonList(cfg)).setInputApk(inFile).setOutputApk(outFile)
            .setV1SigningEnabled(false).setV2SigningEnabled(true).build().sign();
        if (out == null) java.nio.file.Files.move(outFile.toPath(), inFile.toPath(), java.nio.file.StandardCopyOption.REPLACE_EXISTING);
    }
}

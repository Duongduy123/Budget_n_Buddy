import com.budgetbuddy.auth.avatar.AvatarException;
import com.budgetbuddy.auth.avatar.AvatarImageValidator;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.Base64;
import java.util.zip.CRC32;

public class ValidatorCheck {
    static int pass = 0, fail = 0;

    static byte[] img(String fmt, int w, int h) throws Exception {
        BufferedImage bi = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        for (int x = 0; x < w; x++) for (int y = 0; y < h; y++) bi.setRGB(x, y, (x * 7 + y * 13) & 0xFFFFFF);
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        ImageIO.write(bi, fmt, o);
        return o.toByteArray();
    }

    static void expect(String name, byte[] data, String type, String want) {
        String got;
        try {
            var i = AvatarImageValidator.validate(data, type);
            got = "OK:" + i.format() + ":" + i.width() + "x" + i.height();
        } catch (AvatarException e) {
            got = e.status() + ":" + e.code();
        } catch (Throwable t) {
            got = "CRASH:" + t;
        }
        boolean ok = got.startsWith(want);
        if (ok) pass++; else fail++;
        System.out.println((ok ? "PASS " : "FAIL ") + name + "  [" + got + "]");
    }

    static void fixPngIhdr(byte[] png, int w, int h) {
        for (int i = 0; i < 4; i++) { png[16 + i] = (byte) (w >> (24 - 8 * i)); png[20 + i] = (byte) (h >> (24 - 8 * i)); }
        CRC32 c = new CRC32();
        c.update(png, 12, 17);
        long v = c.getValue();
        for (int i = 0; i < 4; i++) png[29 + i] = (byte) (v >> (24 - 8 * i));
    }

    static byte[] riff(byte[]... chunks) {
        int n = 4;
        for (byte[] c : chunks) n += c.length;
        byte[] out = new byte[n + 8];
        System.arraycopy("RIFF".getBytes(StandardCharsets.US_ASCII), 0, out, 0, 4);
        out[4] = (byte) n; out[5] = (byte) (n >> 8); out[6] = (byte) (n >> 16); out[7] = (byte) (n >> 24);
        System.arraycopy("WEBP".getBytes(StandardCharsets.US_ASCII), 0, out, 8, 4);
        int p = 12;
        for (byte[] c : chunks) { System.arraycopy(c, 0, out, p, c.length); p += c.length; }
        return out;
    }

    static byte[] chunk(String id, byte[] body) {
        int pad = body.length & 1;
        byte[] c = new byte[8 + body.length + pad];
        System.arraycopy(id.getBytes(StandardCharsets.US_ASCII), 0, c, 0, 4);
        c[4] = (byte) body.length; c[5] = (byte) (body.length >> 8); c[6] = (byte) (body.length >> 16); c[7] = (byte) (body.length >> 24);
        System.arraycopy(body, 0, c, 8, body.length);
        return c;
    }

    public static void main(String[] a) throws Exception {
        byte[] jpg = img("jpeg", 64, 48), png = img("png", 64, 48);
        byte[] webpLossless = Base64.getDecoder().decode("UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==");
        byte[] webpLossy = Base64.getDecoder().decode("UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA");
        expect("valid JPEG 64x48 (image/jpeg)", jpg, "image/jpeg", "OK:JPEG:64x48");
        expect("valid PNG 64x48 (image/png)", png, "image/png", "OK:PNG:64x48");
        expect("valid WebP lossless 1x1 (image/webp)", webpLossless, "image/webp", "OK:WEBP:1x1");
        expect("valid WebP lossy 1x1 (image/webp)", webpLossy, "image/webp", "OK:WEBP:1x1");
        expect("valid PNG, no declared type", png, null, "OK:PNG");
        expect("valid PNG, application/octet-stream", png, "application/octet-stream", "OK:PNG");
        expect("valid PNG, 'image/png; charset=x'", png, "image/png; charset=x", "OK:PNG");
        expect("spoof: PNG bytes declared image/jpeg", png, "image/jpeg", "400:INVALID_IMAGE");
        expect("spoof: JPEG bytes declared image/png", jpg, "image/png", "400:INVALID_IMAGE");
        expect("spoof: PNG bytes declared text/html", png, "text/html", "400:INVALID_IMAGE");
        expect("text file declared image/png", "hello world, not an image".getBytes(), "image/png", "400:INVALID_IMAGE");
        expect("HTML/script content declared image/jpeg", "<script>alert(1)</script>".getBytes(), "image/jpeg", "400:INVALID_IMAGE");
        expect("GIF bytes", "GIF89a\u0001\u0000\u0001\u0000".getBytes(StandardCharsets.ISO_8859_1), "image/gif", "400:INVALID_IMAGE");
        expect("empty file", new byte[0], "image/png", "400:INVALID_IMAGE");
        expect("JPEG magic + garbage", concat(new byte[]{(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, (byte) 0xE0}, "garbage garbage garbage".getBytes()), "image/jpeg", "400:INVALID_IMAGE");
        expect("truncated JPEG (half)", Arrays.copyOf(jpg, jpg.length / 2), "image/jpeg", "400:INVALID_IMAGE");
        expect("truncated PNG (last 30 bytes cut)", Arrays.copyOf(png, png.length - 30), "image/png", "400:INVALID_IMAGE");
        expect("truncated WebP", Arrays.copyOf(webpLossless, webpLossless.length - 4), "image/webp", "400:INVALID_IMAGE");
        byte[] wTrail = Arrays.copyOf(webpLossless, webpLossless.length + 4);
        expect("WebP with trailing bytes", wTrail, "image/webp", "400:INVALID_IMAGE");
        byte[] vp8x = new byte[10]; vp8x[0] = 0x02; // animation flag
        expect("animated WebP (VP8X anim flag + ANIM)", riff(chunk("VP8X", vp8x), chunk("ANIM", new byte[6])), "image/webp", "400:INVALID_IMAGE");
        expect("WebP with no image data", riff(chunk("EXIF", new byte[4])), "image/webp", "400:INVALID_IMAGE");
        // dimensions
        expect("PNG 4096x1 (limit)", img("png", 4096, 1), "image/png", "OK:PNG:4096x1");
        expect("PNG 4097x1 (over)", img("png", 4097, 1), "image/png", "400:INVALID_IMAGE");
        expect("JPEG 1x4097 (over)", img("jpeg", 1, 4097), "image/jpeg", "400:INVALID_IMAGE");
        byte[] bomb = png.clone(); fixPngIhdr(bomb, 60000, 60000);
        long t0 = System.nanoTime();
        expect("decompression bomb PNG header 60000x60000 (rejected before decode)", bomb, "image/png", "400:INVALID_IMAGE");
        System.out.println("   bomb rejected in " + (System.nanoTime() - t0) / 1_000_000 + " ms");
        byte[] wbomb = chunk("VP8L", new byte[]{0x2F, (byte) 0xFF, (byte) 0xFF, (byte) 0xFF, (byte) 0x0F});
        expect("WebP VP8L 16384x16384 header", riff(wbomb), "image/webp", "400:INVALID_IMAGE");
        // bytes
        byte[] big = Arrays.copyOf(jpg, AvatarImageValidator.MAX_BYTES + 1);
        expect("oversize bytes (5 MiB + 1)", big, "image/jpeg", "413:IMAGE_TOO_LARGE");
        System.out.println("\nSUMMARY pass=" + pass + " fail=" + fail);
        System.exit(fail == 0 ? 0 : 1);
    }

    static byte[] concat(byte[] x, byte[] y) {
        byte[] r = Arrays.copyOf(x, x.length + y.length);
        System.arraycopy(y, 0, r, x.length, y.length);
        return r;
    }
}

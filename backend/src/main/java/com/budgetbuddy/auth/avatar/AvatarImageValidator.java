package com.budgetbuddy.auth.avatar;

import javax.imageio.ImageIO;
import javax.imageio.ImageReadParam;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import javax.imageio.stream.MemoryCacheImageInputStream;
import java.io.ByteArrayInputStream;
import java.util.Iterator;
import java.util.Locale;

/**
 * Validates the real bytes of an avatar candidate. File extension and client MIME are never trusted:
 * the format is decided from magic bytes, dimensions are read from the image header BEFORE any decode
 * (decompression-bomb safe), JPEG/PNG are then fully decoded with source subsampling (small memory, whole stream
 * checked), and WebP is validated structurally (RIFF/VP8/VP8L/VP8X) because the JDK cannot decode it.
 * A declared Content-Type may only contradict the bytes by being absent or application/octet-stream.
 */
public final class AvatarImageValidator {
    public static final int MAX_BYTES = 5 * 1024 * 1024;
    public static final int MAX_DIMENSION = 4096;

    public enum Format { JPEG, PNG, WEBP }

    public record Image(Format format, int width, int height) {}

    private AvatarImageValidator() {}

    public static Image validate(byte[] data, String declaredContentType) {
        if (data == null || data.length == 0) throw AvatarException.invalid("Image is empty");
        if (data.length > MAX_BYTES) throw AvatarException.tooLarge();
        Format format = sniff(data);
        if (format == null) throw AvatarException.invalid("Only JPEG, PNG and WebP images are supported");
        checkDeclaredType(declaredContentType, format);
        return switch (format) {
            case JPEG -> decodeWithImageIo(data, "jpeg", Format.JPEG);
            case PNG -> decodeWithImageIo(data, "png", Format.PNG);
            case WEBP -> parseWebp(data);
        };
    }

    static Format sniff(byte[] d) {
        if (d.length >= 3 && (d[0] & 0xFF) == 0xFF && (d[1] & 0xFF) == 0xD8 && (d[2] & 0xFF) == 0xFF) return Format.JPEG;
        if (d.length >= 8 && (d[0] & 0xFF) == 0x89 && d[1] == 'P' && d[2] == 'N' && d[3] == 'G'
                && d[4] == 0x0D && d[5] == 0x0A && d[6] == 0x1A && d[7] == 0x0A) return Format.PNG;
        if (d.length >= 12 && d[0] == 'R' && d[1] == 'I' && d[2] == 'F' && d[3] == 'F'
                && d[8] == 'W' && d[9] == 'E' && d[10] == 'B' && d[11] == 'P') return Format.WEBP;
        return null;
    }

    private static void checkDeclaredType(String declared, Format actual) {
        if (declared == null || declared.isBlank()) return;
        String type = declared.toLowerCase(Locale.ROOT).split(";", 2)[0].trim();
        if (type.equals("application/octet-stream")) return;
        boolean matches = switch (actual) {
            case JPEG -> type.equals("image/jpeg") || type.equals("image/jpg") || type.equals("image/pjpeg");
            case PNG -> type.equals("image/png") || type.equals("image/x-png");
            case WEBP -> type.equals("image/webp");
        };
        if (!matches) throw AvatarException.invalid("The image content does not match its declared type");
    }

    private static Image decodeWithImageIo(byte[] data, String readerName, Format format) {
        ImageReader reader = null;
        try (ImageInputStream in = new MemoryCacheImageInputStream(new ByteArrayInputStream(data))) {
            Iterator<ImageReader> readers = ImageIO.getImageReadersByFormatName(readerName);
            if (!readers.hasNext()) throw AvatarException.invalid("Unsupported image");
            reader = readers.next();
            reader.setInput(in, true, true);
            int width = reader.getWidth(0);   // header only
            int height = reader.getHeight(0);
            checkDimensions(width, height);
            ImageReadParam param = reader.getDefaultReadParam();
            int step = Math.max(1, (int) Math.ceil(Math.max(width, height) / 512.0));
            param.setSourceSubsampling(step, step, 0, 0);
            if (reader.read(0, param) == null) throw AvatarException.invalid("The image could not be decoded");
            return new Image(format, width, height);
        } catch (AvatarException e) {
            throw e;
        } catch (Exception | OutOfMemoryError e) {
            throw AvatarException.invalid("The image is malformed or truncated");
        } finally {
            if (reader != null) reader.dispose();
        }
    }

    private static void checkDimensions(int width, int height) {
        if (width < 1 || height < 1) throw AvatarException.invalid("The image has no pixels");
        if (width > MAX_DIMENSION || height > MAX_DIMENSION) {
            throw AvatarException.invalid("Image dimensions must be at most " + MAX_DIMENSION + "x" + MAX_DIMENSION + " pixels");
        }
    }

    // ---- WebP (structural) -------------------------------------------------

    private static Image parseWebp(byte[] d) {
        long riffSize = le32(d, 4);
        if (riffSize + 8 != d.length) throw AvatarException.invalid("The WebP file is truncated or has trailing data");
        int pos = 12;
        boolean first = true;
        int canvasW = -1, canvasH = -1, bitW = -1, bitH = -1;
        while (pos < d.length) {
            if (pos + 8 > d.length) throw AvatarException.invalid("The WebP file is truncated");
            String fourcc = new String(d, pos, 4, java.nio.charset.StandardCharsets.US_ASCII);
            long size = le32(d, pos + 4);
            int start = pos + 8;
            if (size > d.length - start) throw AvatarException.invalid("The WebP file is truncated");
            int len = (int) size;
            switch (fourcc) {
                case "VP8X" -> {
                    if (!first || len < 10) throw AvatarException.invalid("Invalid WebP header");
                    if ((d[start] & 0x02) != 0) throw AvatarException.invalid("Animated WebP is not supported");
                    canvasW = le24(d, start + 4) + 1;
                    canvasH = le24(d, start + 7) + 1;
                }
                case "ANIM", "ANMF" -> throw AvatarException.invalid("Animated WebP is not supported");
                case "VP8 " -> {
                    if (len < 10 || (d[start + 3] & 0xFF) != 0x9D || (d[start + 4] & 0xFF) != 0x01 || (d[start + 5] & 0xFF) != 0x2A) {
                        throw AvatarException.invalid("Invalid WebP bitstream");
                    }
                    bitW = le16(d, start + 6) & 0x3FFF;
                    bitH = le16(d, start + 8) & 0x3FFF;
                }
                case "VP8L" -> {
                    if (len < 5 || (d[start] & 0xFF) != 0x2F) throw AvatarException.invalid("Invalid WebP bitstream");
                    long bits = le32(d, start + 1);
                    bitW = (int) (bits & 0x3FFF) + 1;
                    bitH = (int) ((bits >> 14) & 0x3FFF) + 1;
                }
                default -> { /* ALPH, ICCP, EXIF, XMP: skipped */ }
            }
            if (first && !(fourcc.equals("VP8X") || fourcc.equals("VP8 ") || fourcc.equals("VP8L"))) {
                throw AvatarException.invalid("Invalid WebP header");
            }
            first = false;
            long next = (long) start + len + (len & 1);
            if (next > d.length) throw AvatarException.invalid("The WebP file is truncated");
            pos = (int) next;
        }
        if (bitW < 0) throw AvatarException.invalid("The WebP file has no image data");
        int w = canvasW > 0 ? canvasW : bitW;
        int h = canvasH > 0 ? canvasH : bitH;
        if (canvasW > 0 && (canvasW != bitW || canvasH != bitH)) {
            throw AvatarException.invalid("Inconsistent WebP dimensions");
        }
        checkDimensions(w, h);
        return new Image(Format.WEBP, w, h);
    }

    private static int le16(byte[] d, int o) { return (d[o] & 0xFF) | ((d[o + 1] & 0xFF) << 8); }
    private static int le24(byte[] d, int o) { return le16(d, o) | ((d[o + 2] & 0xFF) << 16); }
    private static long le32(byte[] d, int o) { return (le24(d, o) | ((long) (d[o + 3] & 0xFF) << 24)) & 0xFFFFFFFFL; }
}

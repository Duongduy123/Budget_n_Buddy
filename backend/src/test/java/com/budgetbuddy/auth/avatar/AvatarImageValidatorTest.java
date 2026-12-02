package com.budgetbuddy.auth.avatar;
import org.junit.jupiter.api.Test;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import static org.junit.jupiter.api.Assertions.*;
class AvatarImageValidatorTest {
 @Test void acceptsRealPng() throws Exception {assertEquals(2,AvatarImageValidator.validate(TestImages.png(),"image/png").width());}
 @Test void acceptsRealJpeg() throws Exception {assertEquals(AvatarImageValidator.Format.JPEG,AvatarImageValidator.validate(TestImages.image("jpg",3,4),"image/jpeg").format());}
 @Test void acceptsOctetStreamAndMissingType() throws Exception {AvatarImageValidator.validate(TestImages.png(),"application/octet-stream");AvatarImageValidator.validate(TestImages.png(),null);}
 @Test void rejectsMimeSpoofing() throws Exception {assertEquals("INVALID_IMAGE",assertThrows(AvatarException.class,()->AvatarImageValidator.validate(TestImages.png(),"image/jpeg")).code());}
 @Test void rejectsEmptyAndMissing() {assertThrows(AvatarException.class,()->AvatarImageValidator.validate(new byte[0],null));assertThrows(AvatarException.class,()->AvatarImageValidator.validate(null,null));}
 @Test void rejectsHtmlAndGif() {for(byte[] bytes:new byte[][]{"<html>fake</html>".getBytes(),"GIF89a".getBytes()})assertThrows(AvatarException.class,()->AvatarImageValidator.validate(bytes,"image/png"));}
 @Test void rejectsTruncatedImage() {assertThrows(AvatarException.class,()->AvatarImageValidator.validate(new byte[]{(byte)137,80,78,71,13,10,26,10},"image/png"));}
 @Test void byteLimitIsFiveMiB() {assertEquals(413,assertThrows(AvatarException.class,()->AvatarImageValidator.validate(new byte[5*1024*1024+1],null)).status());}
 @Test void rejectsOversizedDimensionsBeforeDecode() throws Exception {var bytes=TestImages.image("png",4097,1);assertEquals(400,assertThrows(AvatarException.class,()->AvatarImageValidator.validate(bytes,"image/png")).status());}
 @Test void permitsDimensionBoundary() throws Exception {assertEquals(4096,AvatarImageValidator.validate(TestImages.image("png",4096,1),"image/png").width());}
 @Test void acceptsStructuralLosslessWebp() {byte[] b=webp();assertEquals(AvatarImageValidator.Format.WEBP,AvatarImageValidator.validate(b,"image/webp").format());}
 @Test void rejectsWebpLengthMismatch() {byte[] b=webp();b[4]=0;assertThrows(AvatarException.class,()->AvatarImageValidator.validate(b,"image/webp"));}
 @Test void rejectsAnimatedWebp() {byte[] b=new byte[30];var v=ByteBuffer.wrap(b).order(ByteOrder.LITTLE_ENDIAN);v.put("RIFF".getBytes()).putInt(22).put("WEBPVP8X".getBytes()).putInt(10).put((byte)2);assertThrows(AvatarException.class,()->AvatarImageValidator.validate(b,"image/webp"));}
 @Test void namespaceNeverCrossesAccountOrTraversal() {assertTrue(AvatarStorage.ownedBy(1,"budgetbuddy/avatars/user-1-safe"));assertFalse(AvatarStorage.ownedBy(1,"budgetbuddy/avatars/user-10-safe"));assertFalse(AvatarStorage.ownedBy(1,"budgetbuddy/avatars/user-1-../x"));}
 private byte[] webp(){byte[] b=new byte[26];ByteBuffer.wrap(b).order(ByteOrder.LITTLE_ENDIAN).put("RIFF".getBytes()).putInt(18).put("WEBPVP8L".getBytes()).putInt(5).put((byte)0x2f).putInt(0);return b;}
}

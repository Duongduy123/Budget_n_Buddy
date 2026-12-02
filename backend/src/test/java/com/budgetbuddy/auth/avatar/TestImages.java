package com.budgetbuddy.auth.avatar;
import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
final class TestImages {
 static byte[] image(String type,int width,int height) throws Exception {
  var out=new ByteArrayOutputStream();
  ImageIO.write(new BufferedImage(width,height,BufferedImage.TYPE_INT_RGB),type,out);return out.toByteArray();
 }
 static byte[] png() throws Exception {return image("png",2,2);}
}

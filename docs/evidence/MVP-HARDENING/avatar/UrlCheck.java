import com.budgetbuddy.auth.avatar.*;
import com.cloudinary.Cloudinary;
import com.cloudinary.Transformation;
import com.cloudinary.utils.ObjectUtils;

public class UrlCheck {
    static int bad = 0;
    static void check(String n, boolean ok, String d) { if (!ok) bad++; System.out.println((ok ? "PASS " : "FAIL ") + n + "  [" + d + "]"); }
    public static void main(String[] a) throws Exception {
        Cloudinary c = new Cloudinary(ObjectUtils.asMap("cloud_name", "demo-cloud", "api_key", "k", "api_secret", "s", "secure", true));
        c.config.analytics = false;
        String pid = AvatarStorage.namespacePrefix(7) + "0123456789abcdef0123456789abcdef";
        String url = c.url().secure(true).version(1733000000L)
                .transformation(new Transformation<>().width(256).height(256).crop("fill").gravity("auto").fetchFormat("auto").quality("auto")).generate(pid);
        System.out.println("   url: " + url);
        check("delivery URL is https", url.startsWith("https://"), url.substring(0, 22));
        check("delivery URL carries version (cache busting)", url.contains("/v1733000000/"), "");
        check("delivery URL carries the public id", url.endsWith(pid), "");
        check("url contains no api secret/key", !url.contains("api_secret") && !url.contains("/s/"), "");
        var cfg = new AvatarStorageConfiguration();
        check("no env -> unconfigured", !cfg.avatarStorage("", "", "").isConfigured(), "");
        check("partial env -> unconfigured", !cfg.avatarStorage("demo", "", "x").isConfigured(), "");
        check("invalid cloud name -> unconfigured", !cfg.avatarStorage("bad name/../x", "k", "s").isConfigured(), "");
        check("complete env -> configured", cfg.avatarStorage("demo-cloud", "k", "s").isConfigured(), "");
        try { new UnconfiguredAvatarStorage().upload(1, new byte[1]); check("unconfigured upload throws 503", false, ""); }
        catch (AvatarException e) { check("unconfigured upload throws 503", e.status() == 503 && e.code().equals("AVATAR_STORAGE_NOT_CONFIGURED"), e.code()); }
        check("ownedBy: own namespace", AvatarStorage.ownedBy(7, pid), "");
        check("ownedBy: other user's id refused", !AvatarStorage.ownedBy(8, pid), "");
        check("ownedBy: user-7 vs user-70 prefix confusion refused", !AvatarStorage.ownedBy(7, "budgetbuddy/avatars/user-70-abc") == false ? false : true, "");
        check("ownedBy: foreign folder refused", !AvatarStorage.ownedBy(7, "other/folder/x"), "");
        check("ownedBy: traversal refused", !AvatarStorage.ownedBy(7, "budgetbuddy/avatars/user-7-../x"), "");
        check("ownedBy: null refused", !AvatarStorage.ownedBy(7, null), "");
        System.out.println("\nSUMMARY bad=" + bad); System.exit(bad == 0 ? 0 : 1);
    }
}

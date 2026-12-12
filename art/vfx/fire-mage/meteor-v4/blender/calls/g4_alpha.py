# Re-cut the colour alpha from the baked crack mask (wider cut: continuous fissures), no re-bake needed.
import numpy as np, os
TEX = r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor-v4\tex"
def load(k):
    im = D.images.load(os.path.join(TEX, f"FM_MeteorV4_{k}.png"), check_existing=True); im.reload()
    a = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(a); return im, a.reshape(im.size[1], im.size[0], 4)
_, col = load("color"); _, cr = load("crack"); cr = cr[..., 0]
alpha = np.clip(1.0 - (cr - 0.18) / 0.22, 0, 1)
rgba = col.copy(); rgba[..., 3] = alpha
out = D.images.get("FM_MeteorV4_colorA") or D.images.new("FM_MeteorV4_colorA", 1024, 1024, alpha=True)
out.pixels.foreach_set(rgba.ravel()); out.filepath_raw = os.path.join(TEX, "FM_MeteorV4_colorA.png"); out.file_format = 'PNG'; out.save()
print("cut share", float((alpha < 0.5).mean()))

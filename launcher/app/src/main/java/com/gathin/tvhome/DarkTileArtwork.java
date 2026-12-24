package com.gathin.tvhome;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.ColorFilter;
import android.graphics.PixelFormat;
import android.graphics.Rect;
import android.graphics.drawable.AdaptiveIconDrawable;
import android.graphics.drawable.Drawable;

/** Fits a brand wordmark or the installed app icon inside a full dark TV card. */
final class DarkTileArtwork extends Drawable {
    private static final int WIDTH = 400;
    private static final int HEIGHT = 225;
    private final Drawable logo;
    private final boolean wordmark;

    static Drawable forApp(Context context, String pkg, Drawable icon) {
        int brand = logoResource(pkg);
        if (brand != 0) return new DarkTileArtwork(context.getDrawable(brand), true);
        Drawable foreground = icon instanceof AdaptiveIconDrawable ? ((AdaptiveIconDrawable) icon).getForeground() : icon;
        return new DarkTileArtwork(foreground == null ? icon : foreground, false);
    }

    private static int logoResource(String pkg) {
        switch (pkg) {
            case "com.disney.disneyplus": return R.drawable.dark_disney_wordmark;
            case "com.netflix.ninja": return R.drawable.dark_netflix_wordmark;
            case "com.amazon.amazonvideo.livingroom": return R.drawable.dark_prime_wordmark;
            case "com.wbd.stream":
            case "com.hbo.hbonow":
            case "com.hbo.hbonow.tv": return R.drawable.dark_hbo_wordmark;
            case "com.google.android.youtube.tv": return R.drawable.dark_youtube_wordmark;
            case "com.google.android.youtube.tvmusic":
            case "com.google.android.apps.youtube.music": return R.drawable.dark_music_wordmark;
            default: return 0;
        }
    }

    private DarkTileArtwork(Drawable logo, boolean wordmark) {
        this.logo = logo.mutate();
        this.wordmark = wordmark;
    }

    @Override protected void onBoundsChange(Rect bounds) {
        int w = logo.getIntrinsicWidth();
        int h = logo.getIntrinsicHeight();
        float aspect = w > 0 && h > 0 ? w / (float) h : 1f;
        float width = Math.min(bounds.width() * (wordmark ? .88f : .82f), bounds.height() * .82f * aspect);
        float height = width / aspect;
        logo.setBounds(Math.round(bounds.exactCenterX() - width / 2),
                Math.round(bounds.exactCenterY() - height / 2),
                Math.round(bounds.exactCenterX() + width / 2),
                Math.round(bounds.exactCenterY() + height / 2));
    }

    @Override public void draw(Canvas canvas) {
        logo.draw(canvas);
    }

    @Override public void setAlpha(int alpha) {
        logo.setAlpha(alpha);
        invalidateSelf();
    }

    @Override public void setColorFilter(ColorFilter filter) {
        logo.setColorFilter(filter);
        invalidateSelf();
    }

    @Override public int getIntrinsicWidth() { return WIDTH; }
    @Override public int getIntrinsicHeight() { return HEIGHT; }
    @Override public int getOpacity() { return PixelFormat.TRANSLUCENT; }
}

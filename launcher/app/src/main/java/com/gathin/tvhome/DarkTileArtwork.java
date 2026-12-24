package com.gathin.tvhome;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.ColorFilter;
import android.graphics.ColorMatrix;
import android.graphics.ColorMatrixColorFilter;
import android.graphics.Paint;
import android.graphics.PixelFormat;
import android.graphics.Rect;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.graphics.drawable.AdaptiveIconDrawable;
import android.graphics.drawable.Drawable;
import android.text.TextPaint;
import android.text.TextUtils;

/** Horizontal artwork for the dark theme. The card supplies its own background and focus outline. */
final class DarkTileArtwork extends Drawable {
    private static final int WIDTH = 400;
    private static final int HEIGHT = 225;
    private static final int DARK_INK = 0xFFFAF8F1;
    private static final Typeface LABEL_FACE = Typeface.create("sans-serif-condensed", Typeface.BOLD);
    private static final ColorMatrixColorFilter MONOCHROME = monochromeFilter();

    private final Drawable foreground;
    private final CharSequence label;
    private final float labelX;
    private final float labelBaseline;
    private final TextPaint paint = new TextPaint(Paint.ANTI_ALIAS_FLAG | Paint.SUBPIXEL_TEXT_FLAG);
    private final boolean wordmarkOnly;

    static Drawable forApp(Context context, String pkg, String label, Drawable icon) {
        if ("com.disney.disneyplus".equals(pkg)) {
            return new DarkTileArtwork(context.getDrawable(R.drawable.dark_disney_wordmark), "", true);
        }
        Drawable foreground = icon instanceof AdaptiveIconDrawable ? ((AdaptiveIconDrawable) icon).getForeground() : icon;
        if (foreground == null) foreground = icon;
        return new DarkTileArtwork(foreground, label, false);
    }

    private DarkTileArtwork(Drawable foreground, String name, boolean wordmarkOnly) {
        this.foreground = foreground.mutate();
        this.wordmarkOnly = wordmarkOnly;
        paint.setColor(DARK_INK);
        paint.setTypeface(LABEL_FACE);
        if (wordmarkOnly) {
            this.label = "";
            labelX = labelBaseline = 0;
            fit(this.foreground, new RectF(22, 16, WIDTH - 22, HEIGHT - 16));
            return;
        }
        this.foreground.setColorFilter(MONOCHROME);
        fit(this.foreground, new RectF(18, 36, 154, HEIGHT - 36));
        labelX = 164;
        float available = WIDTH - labelX - 18;
        paint.setTextSize(50);
        float measured = paint.measureText(name);
        if (measured > available) paint.setTextSize(Math.max(33f, 50f * available / measured));
        this.label = TextUtils.ellipsize(name, paint, available, TextUtils.TruncateAt.END);
        labelBaseline = (HEIGHT - paint.ascent() - paint.descent()) / 2f;
    }

    private static void fit(Drawable image, RectF area) {
        int width = image.getIntrinsicWidth();
        int height = image.getIntrinsicHeight();
        float aspect = width > 0 && height > 0 ? width / (float) height : 1f;
        float fittedWidth = Math.min(area.width(), area.height() * aspect);
        float fittedHeight = fittedWidth / aspect;
        image.setBounds(Math.round(area.centerX() - fittedWidth / 2),
                Math.round(area.centerY() - fittedHeight / 2),
                Math.round(area.centerX() + fittedWidth / 2),
                Math.round(area.centerY() + fittedHeight / 2));
    }

    private static ColorMatrixColorFilter monochromeFilter() {
        ColorMatrix saturation = new ColorMatrix();
        saturation.setSaturation(0f);
        float offset = 16f;
        saturation.postConcat(new ColorMatrix(new float[]{
                1, 0, 0, 0, offset, 0, 1, 0, 0, offset,
                0, 0, 1, 0, offset, 0, 0, 0, 1, 0
        }));
        return new ColorMatrixColorFilter(saturation);
    }

    @Override public void draw(Canvas canvas) {
        Rect bounds = getBounds();
        if (bounds.isEmpty()) return;
        int save = canvas.save();
        canvas.translate(bounds.left, bounds.top);
        canvas.scale(bounds.width() / (float) WIDTH, bounds.height() / (float) HEIGHT);
        foreground.draw(canvas);
        if (!wordmarkOnly) canvas.drawText(label, 0, label.length(), labelX, labelBaseline, paint);
        canvas.restoreToCount(save);
    }

    @Override public void setAlpha(int alpha) {
        foreground.setAlpha(alpha);
        paint.setAlpha(alpha);
        invalidateSelf();
    }

    @Override public void setColorFilter(ColorFilter filter) {
        foreground.setColorFilter(filter == null && !wordmarkOnly ? MONOCHROME : filter);
        paint.setColorFilter(filter);
        invalidateSelf();
    }

    @Override public int getIntrinsicWidth() { return WIDTH; }
    @Override public int getIntrinsicHeight() { return HEIGHT; }
    @Override public int getOpacity() { return PixelFormat.TRANSLUCENT; }
}

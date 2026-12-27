package com.gathin.aurora.rctest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import android.view.InputDevice;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.widget.TextView;
import java.util.ArrayDeque;

public class KeyTestActivity extends Activity {
    private static final String TAG = "PhilcoTeclas";
    private final ArrayDeque<String> lines = new ArrayDeque<>();
    private TextView screen;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        screen = new TextView(this);
        int padding = Math.round(28 * getResources().getDisplayMetrics().density);
        screen.setPadding(padding, padding, padding, padding);
        screen.setTextSize(20);
        screen.setFocusableInTouchMode(true);
        screen.setKeepScreenOn(true);
        setContentView(screen);
        screen.requestFocus();
        draw();
    }

    @Override
    public boolean dispatchKeyEvent(KeyEvent event) {
        if (event.getAction() == KeyEvent.ACTION_DOWN && event.getRepeatCount() == 0) {
            add(deviceName(event.getDevice()) + " | "
                + KeyEvent.keyCodeToString(event.getKeyCode()) + " | scan=" + event.getScanCode());
        }
        return true;
    }

    @Override
    public boolean dispatchGenericMotionEvent(MotionEvent event) {
        InputDevice device = event.getDevice();
        if (device == null || !event.isFromSource(InputDevice.SOURCE_JOYSTICK)) {
            return super.dispatchGenericMotionEvent(event);
        }
        StringBuilder axes = new StringBuilder();
        for (InputDevice.MotionRange range : device.getMotionRanges()) {
            if (range.getSource() != event.getSource()) continue;
            int axis = range.getAxis();
            float value = event.getAxisValue(axis);
            if (Math.abs(value) > Math.max(0.2f, range.getFlat())) {
                axes.append(" ").append(MotionEvent.axisToString(axis)).append("=").append(value);
            }
        }
        if (axes.length() > 0) {
            String line = deviceName(device) + " |" + axes;
            if (!line.equals(lines.peekLast())) add(line);
        }
        return true;
    }

    private String deviceName(InputDevice device) {
        return device == null ? "Dispositivo sem nome" : device.getName();
    }

    private void add(String line) {
        if (lines.size() == 7) lines.removeFirst();
        lines.addLast(line);
        Log.i(TAG, line);
        draw();
    }

    private void draw() {
        StringBuilder content = new StringBuilder(
            "Teste de Teclas Philco\nOriginal: Cima. Xiaomi: Baixo e OK.\n\n");
        if (lines.isEmpty()) content.append("Aguardando teclas…");
        for (String line : lines) content.append(line).append('\n');
        screen.setText(content);
    }
}

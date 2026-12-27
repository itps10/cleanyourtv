package com.gathin.aurora.rcpair;

import android.Manifest;
import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothManager;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.location.LocationManager;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.KeyEvent;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

@SuppressWarnings("MissingPermission")
public final class MainActivity extends Activity {
    private final Handler handler = new Handler(Looper.getMainLooper());
    private TextView status;
    private Button pair;
    private BluetoothLeScanner scanner;
    private BluetoothDevice candidate;
    private BluetoothDevice pending;
    private String address;
    private int signals;

    private final Runnable deadline = () -> {
        stopScan();
        status.setText("O XIAOMI RC não apareceu em 25 segundos. Confira se o Bluetooth do S24 está desligado e tente outra busca.");
    };

    private final ScanCallback callback = new ScanCallback() {
        @Override public void onScanResult(int type, ScanResult result) {
            if (scanner == null) return;
            BluetoothDevice device = result.getDevice();
            String name = result.getScanRecord() == null ? null : result.getScanRecord().getDeviceName();
            if (!"XIAOMI RC".equalsIgnoreCase(name)) name = device.getName();
            if (!device.getAddress().equalsIgnoreCase(address) && !"XIAOMI RC".equalsIgnoreCase(name)) {
                if (signals++ == 0) status.setText("A Philco está recebendo sinais Bluetooth. Ainda procurando o XIAOMI RC.");
                return;
            }
            candidate = device;
            stopScan();
            if (device.getBondState() == BluetoothDevice.BOND_BONDED) {
                status.setText("O XIAOMI RC já está pareado. Teste as setas neste aplicativo.");
                return;
            }
            pair.setEnabled(true);
            pair.requestFocus();
            status.setText("XIAOMI RC encontrado. Selecione Parear e confirme se a TV pedir.");
        }

        @Override public void onScanFailed(int code) {
            stopScan();
            status.setText("A busca Bluetooth da Philco falhou. Código " + code + ".");
        }
    };

    private final BroadcastReceiver bondReceiver = new BroadcastReceiver() {
        @Override public void onReceive(Context context, Intent event) {
            if (!BluetoothDevice.ACTION_BOND_STATE_CHANGED.equals(event.getAction())) return;
            BluetoothDevice device = event.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);
            if (pending == null || !pending.equals(device)) return;
            int state = event.getIntExtra(BluetoothDevice.EXTRA_BOND_STATE, BluetoothDevice.ERROR);
            if (state == BluetoothDevice.BOND_BONDING) return;
            pending = null;
            pair.setEnabled(state != BluetoothDevice.BOND_BONDED);
            status.setText(state == BluetoothDevice.BOND_BONDED
                    ? "Controle pareado. Teste as setas aqui e depois o Aurora."
                    : "A Philco encerrou o pareamento. Coloque o controle em modo de pareamento e tente outra vez.");
        }
    };

    @Override public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        address = getIntent().getStringExtra("address");
        LinearLayout screen = new LinearLayout(this);
        screen.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(28 * getResources().getDisplayMetrics().density);
        screen.setPadding(pad, pad, pad, pad);
        TextView title = new TextView(this);
        title.setText("Controle Xiaomi");
        title.setTextSize(30);
        screen.addView(title);
        status = new TextView(this);
        status.setTextSize(20);
        status.setPadding(0, pad / 2, 0, pad);
        status.setText("Inicie a busca e segure os nove pontinhos e o círculo no controle Xiaomi.");
        screen.addView(status);
        Button scan = new Button(this);
        scan.setText("Buscar XIAOMI RC");
        scan.setOnClickListener(view -> startScan());
        screen.addView(scan);
        pair = new Button(this);
        pair.setText("Parear XIAOMI RC");
        pair.setEnabled(false);
        pair.setOnClickListener(view -> pair());
        screen.addView(pair);
        setContentView(screen);
        scan.requestFocus();
        IntentFilter filter = new IntentFilter(BluetoothDevice.ACTION_BOND_STATE_CHANGED);
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(bondReceiver, filter, Context.RECEIVER_EXPORTED);
        else registerReceiver(bondReceiver, filter);
    }

    private String[] permissions() {
        return Build.VERSION.SDK_INT >= 31
                ? new String[]{Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT}
                : new String[]{Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION};
    }

    private void startScan() {
        if (pending != null) return;
        for (String permission : permissions()) {
            if (checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(permissions(), 1);
                return;
            }
        }
        stopScan();
        candidate = null;
        pair.setEnabled(false);
        signals = 0;
        BluetoothManager manager = getSystemService(BluetoothManager.class);
        BluetoothAdapter adapter = manager == null ? null : manager.getAdapter();
        if (adapter == null || !adapter.isEnabled()) {
            status.setText("Ative o Bluetooth nas configurações da Philco e tente novamente.");
            return;
        }
        LocationManager location = getSystemService(LocationManager.class);
        if (Build.VERSION.SDK_INT >= 28 && Build.VERSION.SDK_INT < 31 && location != null && !location.isLocationEnabled()) {
            status.setText("Nesta versão do Android, ative Localização nas configurações da Philco para procurar Bluetooth LE.");
            return;
        }
        scanner = adapter.getBluetoothLeScanner();
        if (scanner == null) {
            status.setText("A Philco não disponibilizou o scanner Bluetooth LE.");
            return;
        }
        status.setText("Buscando XIAOMI RC. Segure os nove pontinhos e o círculo agora.");
        try {
            scanner.startScan(null, new ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(), callback);
            handler.postDelayed(deadline, 25000);
        } catch (IllegalStateException | SecurityException error) {
            stopScan();
            status.setText("O Android bloqueou a busca. Confira o Bluetooth e as permissões.");
        }
    }

    private void pair() {
        if (candidate == null || pending != null) return;
        pending = candidate;
        pair.setEnabled(false);
        if (candidate.createBond()) {
            status.setText("Pareamento solicitado ao Android. Confirme na tela da TV, se aparecer.");
        } else {
            pending = null;
            pair.setEnabled(true);
            status.setText("A Philco recusou iniciar o pareamento. Tente uma nova busca.");
        }
    }

    private void stopScan() {
        handler.removeCallbacks(deadline);
        if (scanner == null) return;
        BluetoothLeScanner old = scanner;
        scanner = null;
        try { old.stopScan(callback); } catch (IllegalStateException | SecurityException ignored) { }
    }

    @Override public void onRequestPermissionsResult(int request, String[] names, int[] results) {
        super.onRequestPermissionsResult(request, names, results);
        if (request != 1 || results.length == 0) return;
        for (int result : results) {
            if (result != PackageManager.PERMISSION_GRANTED) {
                status.setText("Permita o acesso solicitado para procurar o controle.");
                return;
            }
        }
        startScan();
    }

    @Override public boolean dispatchKeyEvent(KeyEvent event) {
        if (candidate != null && candidate.getBondState() == BluetoothDevice.BOND_BONDED
                && event.getAction() == KeyEvent.ACTION_DOWN && event.getDevice() != null
                && "XIAOMI RC".equalsIgnoreCase(event.getDevice().getName())) {
            status.setText("Tecla recebida do Xiaomi: " + KeyEvent.keyCodeToString(event.getKeyCode()));
        }
        return super.dispatchKeyEvent(event);
    }

    @Override protected void onStop() {
        stopScan();
        super.onStop();
    }

    @Override protected void onDestroy() {
        unregisterReceiver(bondReceiver);
        super.onDestroy();
    }
}

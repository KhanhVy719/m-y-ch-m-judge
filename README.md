# Máy Chấm Judge - VNOJ Judge Server Setup

Script tự động cài đặt **dmoj-judge** (judge server cho VNOJ/DMOJ) trên Ubuntu VPS.

## Yêu cầu

- Ubuntu 20.04 / 22.04
- RAM ≥ 1GB
- Quyền root

## Cách dùng

```bash
bash setup_judge.sh <BRIDGE_HOST> <JUDGE_KEY>
```

### Ví dụ:
```bash
bash setup_judge.sh 123.45.67.89 abc123xyz456...
```

- `BRIDGE_HOST`: IP hoặc domain của máy chạy VNOJ site
- `JUDGE_KEY`: Authentication key lấy từ Admin Panel

  → Vào `http://<BRIDGE_HOST>/admin/judge/judge/add/` → Add Judge → copy key

## Script tự động làm gì?

- ✅ Cài GCC, G++, Python3, Java 17, PyPy3
- ✅ Cài `dmoj-judge` qua pip
- ✅ Tạo file `judge.yml` tự động detect runtime
- ✅ Đăng ký systemd service (tự khởi động khi reboot)
- ✅ Báo kết quả và log debug nếu lỗi

## Quản lý service

```bash
# Xem logs realtime
journalctl -u dmoj-judge -f

# Restart
systemctl restart dmoj-judge

# Dừng
systemctl stop dmoj-judge

# Trạng thái
systemctl status dmoj-judge
```

## Lưu ý

Port `9999` (bridge) trên máy chạy VNOJ phải mở để judge kết nối được.

```bash
# Mở firewall trên máy VNOJ (Windows)
netsh advfirewall firewall add rule name="VNOJ Bridge" dir=in action=allow protocol=TCP localport=9999
```

## Kiến trúc

```
┌─────────────────────────────────┐
│  Máy chủ / Docker               │
│  ┌─────────┐   ┌─────────────┐  │
│  │  VNOJ   │←→ │  Bridged    │  │
│  │  Site   │   │  :9999      │  │
│  └─────────┘   └──────┬──────┘  │
└──────────────────────┼──────────┘
                        │ TCP 9999
              ┌─────────▼──────────┐
              │   VPS Ubuntu       │
              │   dmoj-judge       │
              │   (máy chấm)       │
              └────────────────────┘
```

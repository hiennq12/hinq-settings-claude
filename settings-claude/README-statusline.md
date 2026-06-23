# Hướng dẫn cài Status Line cho Claude Code

Status line là dòng (hoặc nhiều dòng) cố định ở đáy màn hình Claude Code, hiển thị
mọi lúc và **không bị cuộn mất** như banner "welcome back". Tài liệu này giúp dựng lại
status line giống hệt trên một máy mới.

## Kết quả hiển thị

```
user@host ~/projects/onepay [main]  ·  Opus 4.8 think:high
ctx [░░░░░░░░░░] 2.00%  ·  5h [██░░░░░░░░] 7.00% (4h34m)  ·  7d [█░░░░░░░░░] 9.00% (5d6h)
```

- **Dòng 1:** `user@host` + thư mục hiện tại (màu cyan, rút gọn `~` cho $HOME) + `[git-branch]`
  (xanh lá) khi đang trong git repo + **tên model** (tím, `.model.display_name`) + **thinking
  effort** hiện tại (`think:<level>` lấy từ `.effort.level`; hiện `think:off` khi
  `.thinking.enabled = false`).
- **Dòng 2 (quota):**
  - `ctx` = % **context window** đã dùng (`.context_window.used_percentage`) — không có đếm
    ngược vì không theo thời gian.
  - `5h` = % quota cửa sổ **5 giờ** đã dùng + thời gian còn lại tới khi reset.
  - `7d` = % quota **7 ngày** đã dùng + thời gian còn lại tới khi reset.
  - **Thanh bar `[██░░░░░░░░]`** (rộng 10 ô) trực quan hoá mức đã dùng: ô đặc `█` = đã dùng,
    ô `░` xám = còn lại. Số ô làm tròn gần nhất (vd 9% → 1 ô, 65% → 7 ô).
  - Màu phần trăm **và** màu phần đặc của bar: **xanh** `<50%`, **vàng** `50–79%`, **đỏ** `≥80%`.

## Yêu cầu

- `jq` (bắt buộc — parse JSON đầu vào). Cài: `apt install jq` / `brew install jq`.
  - **Script tự kiểm tra `jq` trước khi chạy.** Nếu máy chưa cài, status line sẽ
    dừng lại và hiện cảnh báo màu đỏ kèm **đúng câu lệnh cài theo hệ điều hành**, ví dụ:
    `⚠ statusline cần jq — chạy: brew install jq` (macOS) hoặc `sudo apt install jq`
    (Debian/Ubuntu). Tự nhận diện: macOS→`brew`, Linux→`apt`/`dnf`/`pacman`/`zypper`/`yum`/`apk`,
    không nhận ra→link tải chính thức.
- `git` (tùy chọn — chỉ để hiện branch).
- Claude Code phiên bản đủ mới để truyền `rate_limits` vào status line
  (kiểm tra: phần "Tự kiểm tra dữ liệu đầu vào" bên dưới). Đã xác nhận trên `v2.1.186`.

## Tương thích macOS & Linux

Script đã được viết để chạy trên cả hai:

| Yếu tố | Tình trạng |
|---|---|
| **bash 3.2** (mặc định trên macOS) | ✅ OK — chỉ dùng cú pháp có từ bash 3.0 (`${var/#.../...}`, `+=`, `local`, `printf '%.2f'`) |
| **bash 4/5** (Linux) | ✅ Đã test trên bash 5.2 |
| **Shell mặc định zsh** (macOS) | ✅ Không ảnh hưởng — `settings.json` luôn gọi qua `bash`, không phụ thuộc shell đăng nhập |
| `hostname -s`, `date +%s`, `printf %f` | ✅ Giống nhau trên BSD (Mac) và GNU (Linux) |
| Git branch | ✅ Dùng `git branch --show-current` (git ≥ 2.22, ra 2019) — không phụ thuộc khác biệt grep/sed giữa BSD và GNU |
| `jq` | ⚠️ **Phải tự cài** — xem mục Yêu cầu |

**Hai điểm DUY NHẤT phải để ý khi đổi máy:**
1. Cài `jq` (Mac: `brew install jq`, Linux: `apt install jq` / `dnf install jq`).
2. Sửa đường dẫn trong `settings.json` cho khớp `$HOME` (xem bước 2). Dùng `~` cho chắc.

> Ghi chú: nếu Mac của bạn cài bash mới qua Homebrew (`/opt/homebrew/bin/bash`),
> vẫn không sao — script không yêu cầu bash 4+, bash 3.2 hệ thống chạy được.

## Cài đặt trên máy mới (3 bước)

### 1. Copy script

Đặt `statusline-command.sh` (nằm cùng thư mục với file README này) vào `~/.claude/`:

```bash
mkdir -p ~/.claude
cp statusline-command.sh ~/.claude/statusline-command.sh
chmod +x ~/.claude/statusline-command.sh
```

### 2. Khai báo trong settings.json

Thêm khối `statusLine` vào `~/.claude/settings.json` (tạo file nếu chưa có).
Nếu file đã có nội dung, chỉ cần **gộp thêm** khóa `"statusLine"`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash /root/.claude/statusline-command.sh"
  }
}
```

> ⚠️ Sửa đường dẫn `/root/.claude/...` cho khớp `$HOME` của máy mới
> (ví dụ macOS: `/Users/<tên>/.claude/statusline-command.sh`).
> Có thể dùng `bash ~/.claude/statusline-command.sh` cho gọn.

### 3. Khởi động lại Claude Code

Status line sẽ xuất hiện ngay. Nó tự refresh sau mỗi lần Claude gọi API.

## Cách hoạt động

Claude Code chạy lệnh trong `statusLine.command` và **truyền một JSON qua stdin** mỗi
lần render. Script đọc JSON đó bằng `jq`. Các trường được dùng:

| Trường JSON | Dùng để |
|---|---|
| `.cwd` | thư mục hiện tại |
| `.model.display_name` | tên model (dòng 1) |
| `.effort.level` | thinking effort hiện tại (`high`/`medium`/`low`) |
| `.thinking.enabled` | bật/tắt thinking → hiện `think:off` khi `false` |
| `.context_window.used_percentage` | % context window đã dùng |
| `.rate_limits.five_hour.used_percentage` | % quota 5h |
| `.rate_limits.five_hour.resets_at` | mốc reset 5h (unix timestamp) |
| `.rate_limits.seven_day.used_percentage` | % quota 7 ngày |
| `.rate_limits.seven_day.resets_at` | mốc reset 7 ngày (unix timestamp) |

Quota là dữ liệu **server-side, tính theo tài khoản** (gộp mọi tab/thiết bị), không phải
máy tự đếm — nên không bị đếm trùng khi mở nhiều tab. Lưu ý: mỗi tab chỉ cập nhật con số
khi *chính tab đó* gọi API, nên tab đang để yên có thể hiển thị giá trị hơi cũ cho tới
lần request kế tiếp.

## Tự kiểm tra dữ liệu đầu vào (debug)

Muốn xem chính xác JSON mà Claude Code gửi vào (để biết máy đó có `rate_limits` không),
thêm tạm dòng này ngay sau `input=$(cat)` trong script:

```bash
echo "$input" > /tmp/claude-statusline-input.json
```

Rồi mở Claude Code, gõ gì đó cho status line refresh, và xem file:

```bash
jq . /tmp/claude-statusline-input.json
```

Nếu **không** thấy khóa `rate_limits` → bản Claude Code quá cũ, hãy cập nhật.
Nhớ **xóa dòng debug** sau khi xong.

## Test script không cần mở Claude Code

```bash
echo '{
  "cwd": "'"$HOME"'/projects/demo",
  "rate_limits": {
    "five_hour": { "used_percentage": 7.0000001, "resets_at": '"$(( $(date +%s) + 16440 ))"' },
    "seven_day": { "used_percentage": 9, "resets_at": '"$(( $(date +%s) + 455760 ))"' }
  }
}' | bash ~/.claude/statusline-command.sh; echo
```

## Tùy biến nhanh

- **Đổi màu / ngưỡng cảnh báo:** sửa hàm `pct_color` (mã màu ANSI: `31`=đỏ, `33`=vàng, `32`=xanh, `36`=cyan, `90`=xám).
- **Số chữ số thập phân:** sửa `pct_fmt` → `printf '%.2f'` (đổi `2` thành số bạn muốn).
- **Độ rộng thanh bar:** đổi tham số thứ 2 khi gọi `make_bar "$h5_pct" 10` (vd `20` cho bar dài hơn).
- **Ký tự thanh bar:** sửa 2 ký tự `█` / `░` trong hàm `make_bar`. Muốn thuần ASCII thì
  đổi thành `#` / `-`. Bỏ `[ ]` bao quanh thì sửa chuỗi `printf` ở khối lắp `quota`.
- **Thêm model/cost/context:** các trường khác trong JSON gồm `.model.display_name`,
  `.cost.total_cost_usd`, `.context_window.used_percentage`, `.version`, `.output_style.name`...
  Đọc tương tự bằng `jq -r '.<đường_dẫn>'`.

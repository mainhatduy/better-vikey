**Tiếng Việt** | [English](README.en.md)

# Better-ViKey cho macOS

Bộ gõ tiếng Việt thuần macOS (macOS 13+, Apple Silicon / Universal) sử dụng nhân Rust dùng chung (`crates/engine`, `crates/core`) và giao diện SwiftUI bản địa (`macos/`). Ngôn ngữ giao diện mặc định là **Tiếng Việt**, hỗ trợ chuyển đổi trực tiếp giữa **Tiếng Việt** và **English** không cần khởi động lại ứng dụng.

## Vấn đề ứng dụng giải quyết

- **Lỗi mất chữ đầu trên thanh địa chỉ Chrome (`cais` → `ái`):** Luồng gõ cũ chèn ký tự tạm `U+202F` rồi gửi phím Backspace bù. Khi thanh địa chỉ Google Chrome bật gợi ý nối tiếp (inline autocomplete) và bỏ qua ký tự tạm, một lần Backspace dư sẽ xóa mất chữ `c`. Better-ViKey dùng `ChromeOmniboxDetector` (theo dõi focus qua Accessibility mà không đọc nội dung ô nhập) kết hợp chọn vùng bằng `Shift + ←` và thay thế trực tiếp bằng chuỗi Unicode.
- **Giao diện bộ gõ macOS rườm rà, thiếu tính bản địa:** Better-ViKey dùng giao diện SwiftUI tối giản chuẩn macOS với `NavigationSplitView` gồm 4 tab (`Gõ tiếng Việt`, `Gõ tắt`, `Ứng dụng`, `Hệ thống`), `Form` nhóm gọn, điều khiển hệ thống bản địa, hỗ trợ giao diện Sáng / Tối / Hệ thống, hiệu ứng Liquid Glass trên macOS 26+ và nhãn cấu hình ngắn gọn.
- **Nặng nề và lo ngại quyền riêng tư từ tính năng AI / đám mây:** Better-ViKey loại bỏ hoàn toàn AI Translate, Gemini API và Action Panel. Quá trình gõ chạy 100% ngoại tuyến, không gọi API bên ngoài, tự tạm tắt trong các ô mật khẩu Secure Input và không chiếm phím tắt `Ctrl+Option+T` hay `Ctrl+Option+A`.
- **Vướng víu khi gõ song ngữ Việt – Anh giữa nhiều ứng dụng:** Hỗ trợ nhớ chế độ V/E theo từng ứng dụng, danh sách ứng dụng loại trừ (Terminal, IDE), kiểm tra chính tả, khôi phục từ không phải tiếng Việt và từ tiếng Anh, phím `Esc` hoàn tác từ, phím tạm tắt và gõ tắt hỗ trợ nhập từ UniKey / OpenKey.

## Tính năng chính

- **Kiểu gõ:** `Telex`, `VNI`, `Simple Telex 1`, `Simple Telex 2`.
- **Bảng mã:** `Unicode`, `TCVN3`, `VNI Windows`, `Unicode tổ hợp`.
- **Gõ thông minh:** Kiểm tra chính tả, đặt dấu tự do, vị trí dấu mới/cũ, khôi phục từ không phải tiếng Việt / tiếng Anh, Telex nhanh, phụ âm đầu/cuối nhanh, phụ âm thêm, tự viết hoa đầu câu, nhớ chế độ theo ứng dụng, `Esc` hoàn tác từ.
- **Gõ tắt (Macros):** Hỗ trợ biến động `{date}`, `{time}`, `{clipboard}`, `{cursor}`, tự viết hoa theo từ viết tắt và nhập trực tiếp từ file UniKey / OpenKey.
- **Quản lý ứng dụng & cấu hình:** Danh sách ứng dụng loại trừ theo bundle ID, giao diện song ngữ Việt / Anh tức thì, sao lưu và khôi phục toàn bộ cài đặt + gõ tắt qua file TOML.

## Cài đặt và thiết lập lần đầu

1. Thoát EVKey hoặc các bộ gõ bên thứ ba khác. Chọn nguồn nhập **ABC** của macOS.
2. Build từ mã nguồn hoặc mở `build/Better-ViKey.app`.
3. Trong **Cài đặt hệ thống → Quyền riêng tư & Bảo mật**, bật **Trợ năng** cho Better-ViKey. Bật **Giám sát đầu vào** nếu macOS yêu cầu. Mở lại ứng dụng nếu được nhắc.
4. Để chuyển ngôn ngữ giao diện (`Tiếng Việt` / `English`), mở popup trên thanh menu ở mục **Ngôn ngữ** hoặc vào tab **Hệ thống** trong cửa sổ Cài đặt.

Ứng dụng dùng bundle ID `com.mainhatduy.bettervikey` và lưu cấu hình tại `~/Library/Application Support/Better-ViKey`.

## Sửa lỗi Chrome Omnibox và benchmark

Với `cais`, engine yêu cầu thay `ai` bằng `ái`. Thay vì chèn ký tự tạm `U+202F` và xóa ba lần, khi `ChromeOmniboxDetector` xác định focus đang nằm trên thanh địa chỉ Google Chrome (`com.google.Chrome`), Better-ViKey gửi hai lần `Shift + ←` để chọn `ai` (đồng thời mở rộng vùng gợi ý nối tiếp nếu có), rồi thay thế trực tiếp bằng `ái` qua sự kiện Unicode. Bộ nhận diện chỉ kiểm tra cây giao diện Accessibility và không đọc nội dung ô nhập; ngoài thanh địa chỉ, trong trang web hoặc khi xử lý macro / phím gửi lại, ứng dụng giữ luồng chuẩn và tự tạm tắt khi Secure Input bật.

Trên macOS 27.2 ARM64, toàn bộ **59 test Rust** (`cargo test --locked`) và **Swift `EVKeyKitSelfCheck`** đều đạt.

| Mô phỏng gõ `cais` | Không gợi ý | Có gợi ý nối tiếp |
| --- | ---: | ---: |
| Xử lý ngay từng phím | 100/100 | 100/100 |
| Xử lý sau khi cả chuỗi đã vào hàng đợi | 100/100 | 100/100 |

Đo 5.000 lượt tạo `CGEvent` cho thao tác đổi dấu cuối của `cais` bằng Swift debug (sau 100 lượt làm nóng):

| Cách gửi | P50 | P99 |
| --- | ---: | ---: |
| Ký tự tạm và Backspace | 3,750 µs | 4,375 µs |
| Chọn rồi thay thế | 2,417 µs | 2,709 µs |

Engine Rust bản release đạt P50 **125 ns** mỗi phím.

## Build và kiểm thử

Yêu cầu macOS 13+, Apple Silicon (hoặc Universal với target `x86_64-apple-darwin`), Swift 6, Xcode / Command Line Tools và Rust stable hỗ trợ edition 2024. Chạy từ thư mục gốc:

```sh
./scripts/build-macos.sh
codesign --verify --deep --strict build/Better-ViKey.app
cargo test --locked
swift run --package-path macos EVKeyKitSelfCheck
```

Chạy thêm benchmark nếu cần:

```sh
cargo run --locked --release -p evkey-core --example bench_keys
swift run --package-path macos EVKeyKitSelfCheck --bench-omnibox
```

Script build mặc định ký ad hoc (có thể truyền `CODESIGN_IDENTITY` để dùng chứng chỉ riêng và `--universal` để build Universal binary).

## Nguồn tham khảo & Bản quyền

- [`ngocnc/EVKey`](https://github.com/ngocnc/EVKey) (fork từ commit [`7dd9d7c`](https://github.com/ngocnc/EVKey/tree/7dd9d7c91655b4d912330c6b73b8f6cd3ea2d3b8), bản quyền Chris Nguyen) — nền tảng nhân Rust (`crates/engine`, `crates/core`), C FFI và ứng dụng macOS ban đầu.
- [`tuyenvm/OpenKey`](https://github.com/tuyenvm/OpenKey) — thuật toán bộ gõ tiếng Việt gốc được chuyển sang Rust trong `crates/engine`.
- [Chromium `omnibox_view_views.cc`](https://github.com/chromium/chromium/blob/main/chrome/browser/ui/views/omnibox/omnibox_view_views.cc) — tham chiếu hướng chọn vùng gợi ý nối tiếp (inline autocomplete) dùng cho bản sửa thanh địa chỉ Chrome.
- Giấy phép: [`GPL-3.0-only`](LICENSE), giữ nguyên thông tin bản quyền từ mã nguồn gốc.

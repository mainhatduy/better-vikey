# Better-ViKey 0.1.0 cho macOS

Bản phát triển cho Apple Silicon, tập trung vào lỗi gõ `cais` thành `ái` trong thanh địa chỉ Google Chrome. Mã nguồn dựa trên [ngocnc/EVKey tại 7dd9d7c](https://github.com/ngocnc/EVKey/tree/7dd9d7c91655b4d912330c6b73b8f6cd3ea2d3b8), với engine chuyển từ [OpenKey](https://github.com/tuyenvm/OpenKey). Giữ bản quyền của Chris Nguyen và giấy phép [GPL-3.0-only](LICENSE). Thay đổi ngày 20/12/2026 nằm ở ứng dụng macOS và cách đóng gói. Các crate Rust và phần Windows giữ nguyên.

## Dùng bản thử

1. Thoát EVKey và các bộ gõ bên thứ ba khác. Chọn nguồn nhập ABC của macOS.
2. Mở `build/Better-ViKey.app`. Trong **Cài đặt hệ thống → Quyền riêng tư & Bảo mật**, bật **Trợ năng** cho Better-ViKey. Bật **Giám sát đầu vào** nếu macOS yêu cầu. Mở lại ứng dụng nếu được nhắc.
3. Chọn chế độ **V**, **Telex** và **Unicode**. Trong Chrome, nhấn `⌘L`, gõ từng phím `c a i s` và kiểm tra kết quả `cái`. Thử lại khi Chrome tô sáng phần gợi ý sau `cai`. Không cần nhấn Enter.
4. Để quay lại bộ gõ cũ, thoát Better-ViKey từ thanh menu rồi mở EVKey.

Ứng dụng dùng bundle ID và LaunchAgent `com.mainhatduy.bettervikey`, thư mục `~/Library/Application Support/Better-ViKey` và dịch vụ Keychain `com.mainhatduy.bettervikey/gemini`. Bản macOS này không cài bản cập nhật từ upstream. Thư mục `references/` nằm ngoài Git và không cần thiết khi build.

## Cách sửa

Với `cais`, engine yêu cầu thay `ai` bằng `ái`. Luồng cũ chèn ký tự tạm U+202F rồi xóa ba lần. Nếu ô nhập bỏ qua ký tự đó, chữ `c` cũng bị xóa. Đây là một cách tái hiện triệu chứng trong mô phỏng. Nguyên nhân trên máy thật vẫn cần xác nhận.

Trong thanh địa chỉ, Better-ViKey bỏ cả ký tự tạm lẫn lần xóa bù. Hai lần Shift + ← chọn `ai` và mở rộng vùng gợi ý đang chọn nếu có. Sau đó ứng dụng gửi `ái` qua sự kiện Unicode. Cách này dựa vào hướng chọn của [gợi ý trong Chromium](https://github.com/chromium/chromium/blob/main/chrome/browser/ui/views/omnibox/omnibox_view_views.cc).

Bộ nhận diện theo dõi focus bằng Accessibility trong Google Chrome ổn định (`com.google.Chrome`). Nó kiểm tra cây giao diện, định danh hoặc nhãn tiếng Việt và tiếng Anh. Luồng bàn phím chỉ đọc kết quả đã lưu. Bộ nhận diện không đọc nội dung ô nhập. Khi chưa nhận diện được, khi ở trong trang web hoặc khi xử lý macro và phím gửi lại, ứng dụng dùng luồng cũ. Secure Input tạm ngừng chuyển đổi.

## Build và kiểm thử

Máy phát triển cần macOS 13+, Apple Silicon, Swift 6, Xcode hoặc Command Line Tools và Rust stable hỗ trợ edition 2024. Chạy từ thư mục gốc.

```sh
scripts/build-macos.sh
codesign --verify --deep --strict build/Better-ViKey.app
cargo test --locked
cargo run --locked --release -p evkey-core --example bench_keys
swift run --package-path macos EVKeyKitSelfCheck --bench-omnibox
```

Nếu chỉ có Command Line Tools trên macOS 27 và thiếu SwiftUI macros, dùng `export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk` khi SDK này đã cài. Script build tự chọn SDK đó. Ký mặc định là ad hoc nên có thể phải cấp lại quyền sau khi biên dịch. Có thể chỉ định chứng chỉ qua `CODESIGN_IDENTITY`. Tùy chọn `--universal` cần thêm Rust target `x86_64-apple-darwin`.

## Kết quả kiểm thử cục bộ

Trên macOS 27.2 ARM64, 59 test Rust và Swift self-check đều đạt. Bài test Swift dùng engine thật qua FFI, tạo CGEvent trong bộ nhớ và đưa chúng vào mô hình ô nhập. Các sự kiện thử không được gửi đến desktop.

| Mô phỏng gõ `cais` | Không gợi ý | Có gợi ý nối tiếp |
| --- | ---: | ---: |
| Xử lý ngay từng phím | 100/100 | 100/100 |
| Xử lý sau khi cả chuỗi đã vào hàng đợi | 100/100 | 100/100 |

Các ca bổ sung gồm `dd`, `aas`, `uw`, `vieejt`, `dduowngf`, `xin chaof`, gõ xen tiếng Anh, chữ hoa, Esc, Backspace, di chuyển con trỏ, macro, Secure Input và loại bỏ kết quả focus cũ.

Một lần đo 5.000 lượt tạo CGEvent cho thao tác đổi dấu cuối của `cais` bằng Swift debug, sau 100 lượt làm nóng.

| Cách gửi | P50 | P99 |
| --- | ---: | ---: |
| Ký tự tạm và Backspace | 3,750 µs | 4,375 µs |
| Chọn rồi thay thế | 2,417 µs | 2,709 µs |

Engine Rust release có P50 125 ns mỗi phím trước và sau thay đổi. Các số đo trên không bao gồm thời gian Chrome nhận sự kiện hay hiển thị chữ.

**Chưa nghiệm thu trực tiếp trên Chrome.** Kiểm tra khi không có gợi ý và khi gợi ý đang được tô sáng, mỗi trạng thái 100 lần ở tốc độ thường và 100 lần gõ nhanh. Thử cả thanh địa chỉ trống và URL đang được chọn, chuyển tab và cửa sổ, rồi kiểm tra ô nhập của Gmail, Google Search và ChatGPT. Kết quả cần giữ nguyên chữ đầu, không thừa dấu cách hoặc U+202F và không làm đổi cách gõ trong trang web.

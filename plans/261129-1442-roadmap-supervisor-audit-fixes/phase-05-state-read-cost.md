---
phase: 5
title: "Giảm chi phí đọc state.md"
status: blocked
priority: P3
effort: ước sau khi đo
dependencies: ["số đo của một lần giám sát dài sau khi phase 1–4 vào main"]
---

# Phase 5: giảm chi phí đọc `state.md`

## Bối cảnh

Phát hiện 4. Lần giám sát os-widget M3–M5 có `state.md` 35 KB và `sessions.md` 10 KB, khoảng
11 nghìn token mỗi lần đọc ở Resume bước 1. Phần Decisions chỉ thêm, không rút gọn.
`supervisor-check.sh resume` đã in Config, phiên đang chạy, mục đã accept và việc phải làm.

Báo cáo đề nghị làm sau một lần giám sát dài nữa để đo lại; phase này bị chặn tới lúc đó.

## Điều kiện mở khoá

Một lần giám sát ≥ 10 mục chạy trên skill đã có phase 1–4. Ghi lại kích thước `state.md`,
`sessions.md` theo thời gian và số lần chúng bị Read mỗi lượt thức dậy (từ transcript).

## Hướng dự kiến (xác nhận lại sau khi đo)

1. Resume bước 1: chạy `supervisor-check.sh resume` trước; chỉ Read `state.md` và `sessions.md` khi
   nội dung Items và Decisions không còn trong hội thoại. Sau compaction vẫn đọc đầy đủ.
2. Khi `confirm` một mục, giám sát viên chuyển các dòng Decisions chỉ thuộc mục đó sang
   `<dir>/decisions.archive.md` (bằng Edit/Write, vì `state.md` không phải file chỉ-script).

## Kiểm tra (khi mở khoá)

Test giới hạn và test script vẫn qua; một lần giám sát dài tiếp theo cho thấy token cache-read trung
vị mỗi lượt thức dậy giảm so với số đo ở điều kiện mở khoá.

## Rủi ro

Giám sát viên bỏ sót một quyết định cũ khi không đọc lại `state.md`. Vì vậy giữ đọc đầy đủ sau
compaction và không bao giờ chuyển dòng Decisions của mục chưa done.

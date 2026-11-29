---
title: "Xây dựng roadmap-supervisor"
description: "Nhật ký xây skill roadmap-supervisor cho Claude Code: một phiên giám sát không viết code điều phối nhiều phiên worker. Mỗi phần là một vấn đề thật và cách sửa."
topic: "agent-skills"
prefix: "RS"
total: 9
started: "2026-11-17"
upcoming:
  - partNo: 2
    title: "Câu hỏi bị trôi: sổ quyết định và watcher không dùng model"
  - partNo: 3
    title: "Bốn lỗi của watcher và cách chặn từng lỗi"
  - partNo: 4
    title: "Thấy ⏳N mà không biết sổ ở đâu: thông báo bấm được"
  - partNo: 5
    title: "Sổ phình to và rải rác: lưu trữ, ghi CAS và thư mục chung"
  - partNo: 6
    title: "Danh sách Gotchas không chặn được lỗi lặp: cổng nghiệm thu bằng script"
  - partNo: 7
    title: "Worker kẹt ở cùng một hộp thoại quyền: học luật allow từ log"
  - partNo: 8
    title: "Việc tay bị trôi và một mật khẩu bị in ra"
  - partNo: 9
    title: "Kiểm định skill: mỗi quy trình một chủ, mỗi phép kiểm phải biết fail"
---

# Xây dựng roadmap-supervisor

roadmap-supervisor là một skill cho Claude Code. Nó biến một phiên thành giám sát viên không viết code: chia một roadmap theo milestone hoặc một plan theo phase thành từng việc, mở cho mỗi việc một phiên worker riêng dưới Herdr, theo dõi báo cáo, kiểm tra trước khi nhận, chuyển câu hỏi cho người vận hành và dọn phiên khi xong.

Series đi theo dòng thời gian, từ bản đầu tiên ngày 2026-11-17 tới đợt kiểm định skill ngày 2026-11-29. Mỗi phần kể một vấn đề thật mà skill gặp, điều học được và cách sửa, kèm số test và kích thước file đo trên repo. Cuối mỗi phần là vấn đề mà phần sau giải quyết.

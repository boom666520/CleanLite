#!/usr/bin/env bash
# 发版前自检：把容易复发的问题先扫一遍，扫不过就不发。
set -u
cd "$(dirname "$0")/.."
fail=0
say() { printf "%s\n" "$1"; }

say "== 1. 强制深色（除全屏预览/裁剪这类天生黑底页面）=="
hits=$(grep -rn "preferredColorScheme" CleanLite --include=*.swift | grep -v "ViewerPage.swift" | grep -v "CropView.swift" || true)
if [ -n "$hits" ]; then echo "$hits"; say "  ✗ 有页面在强制深浅色"; fail=1; else say "  ✓ 无"; fi

say "== 2. 黑底写死（同上，只允许 ViewerPage / CropView）=="
hits=$(grep -rn "Color.black.ignoresSafeArea\|Color(.black)" CleanLite --include=*.swift | grep -v "ViewerPage.swift" | grep -v "CropView.swift" || true)
if [ -n "$hits" ]; then echo "$hits"; say "  ✗ 有页面写死黑底"; fail=1; else say "  ✓ 无"; fi

say "== 3. 强制解包 / 强制转换 =="
hits=$(grep -rn "try! \| as! \|\.first!\|\.last!\|\.firstObject!" CleanLite --include=*.swift || true)
if [ -n "$hits" ]; then echo "$hits"; say "  ✗ 有强解包"; fail=1; else say "  ✓ 无"; fi

say "== 4. 屏幕坐标与图片像素混用（裁剪/预览的高危点）=="
hits=$(grep -rn "\.scale\b" CleanLite/Views/CropView.swift CleanLite/Services/MediaLoader.swift 2>/dev/null | grep -v "UIScreen.main.scale" || true)
say "  · 人工确认以下换算都基于归一化坐标："
[ -n "$hits" ] && echo "$hits"

say "== 5. iOS 兼容易错 API =="
hits=$(grep -rn "onChange(of: .*) { " CleanLite --include=*.swift | grep -c "," || true)
say "  · onChange 双参数写法数量：$hits（iOS16 目标是 0）"

say "== 6. 空数据路径（每个列表/网格都要有 0 条时的界面）=="
for f in CleanLite/Views/*.swift; do
  if grep -q "ForEach\|LazyVGrid" "$f" && ! grep -q "isEmpty\|Count > 0\|count == 0" "$f"; then
    say "  ✗ $(basename $f) 有列表但没有空态"; fail=1
  fi
done
say "  · 检查完毕"

say "== 7. Flutter 端静态分析 =="
if [ -x /home/user/.cache/flutter/bin/flutter ]; then
  ( cd flutter && /home/user/.cache/flutter/bin/flutter analyze --no-pub 2>&1 | tail -5 )
else
  say "  · 本机没装 Flutter SDK，跳过（CI 会编译验证）"
fi

say ""
if [ "$fail" = "0" ]; then say "自检通过"; else say "自检有问题，别发"; fi
exit $fail

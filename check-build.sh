#!/bin/bash

echo "=== 检查构建配置 ==="
echo ""

echo "1. 检查 vite.config.ts 中的 base 配置："
grep "base:" vite.config.ts
echo ""

echo "2. 检查构建后的 index.html 中的资源路径："
if [ -f "dist/index.html" ]; then
    echo "找到 dist/index.html，资源路径："
    grep -E "(src=|href=)" dist/index.html | grep assets
    echo ""
    
    echo "3. 检查 assets 目录是否存在："
    if [ -d "dist/assets" ]; then
        echo "✓ dist/assets 目录存在"
        echo "文件列表："
        ls -lh dist/assets/ | head -5
    else
        echo "✗ dist/assets 目录不存在"
    fi
else
    echo "✗ dist/index.html 不存在，请先执行 yarn build"
fi

echo ""
echo "=== 检查完成 ==="
echo ""
echo "如果资源路径是 /digit/assets/... 说明构建正确"
echo "如果资源路径是 /assets/... 说明需要检查 vite.config.ts"

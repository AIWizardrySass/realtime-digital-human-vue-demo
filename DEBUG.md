# 部署问题调试指南

## 问题：重新打包后资源文件仍然 404

### 步骤 1：确认构建文件正确

在**本地**检查构建后的文件：

```bash
# 查看 index.html 中的资源路径
cat dist/index.html

# 应该看到类似：
# <script type="module" crossorigin src="/digit/assets/index-xxx.js"></script>
# <link rel="stylesheet" href="/digit/assets/index-xxx.css">
```

**如果路径是 `/assets/...` 而不是 `/digit/assets/...`，说明构建配置有问题。**

### 步骤 2：确认文件已上传到服务器

在**服务器**上检查：

```bash
# 进入 dist 目录
cd /path/to/realtime-digital-human-vue-demo/dist

# 检查文件是否存在
ls -la assets/

# 检查 index.html 内容
cat index.html | grep assets

# 应该看到 /digit/assets/... 路径
```

### 步骤 3：检查 nginx 配置

在**服务器**上执行：

```bash
# 查看当前生效的 nginx 配置
sudo nginx -T | grep -A 20 "location /digit"

# 检查配置语法
sudo nginx -t
```

确保配置中包含：

```nginx
location /digit/ {
    alias /实际的绝对路径/realtime-digital-human-vue-demo/dist/;
    try_files $uri $uri/ /digit/index.html;
}
```

### 步骤 4：检查文件权限

```bash
# 检查文件权限
ls -la /path/to/realtime-digital-human-vue-demo/dist/assets/

# 如果权限不对，设置正确的权限
sudo chown -R www-data:www-data /path/to/realtime-digital-human-vue-demo/dist
sudo chmod -R 755 /path/to/realtime-digital-human-vue-demo/dist
```

### 步骤 5：查看 nginx 错误日志

```bash
# 实时查看错误日志
sudo tail -f /var/log/nginx/error.log

# 然后访问页面，查看具体错误信息
```

### 步骤 6：测试文件访问

在**服务器**上直接测试：

```bash
# 测试 index.html
curl http://localhost/digit/

# 测试资源文件（替换为实际的文件名）
curl http://localhost/digit/assets/index-aa623f08.js

# 如果本地可以访问，但外部 IP 不行，可能是防火墙问题
```

### 步骤 7：清除浏览器缓存

在浏览器中：
- 按 `Ctrl+Shift+R` (Windows/Linux) 或 `Cmd+Shift+R` (Mac) 强制刷新
- 或者打开开发者工具，勾选 "Disable cache"

### 步骤 8：验证 nginx 配置已重载

```bash
# 重载配置
sudo nginx -s reload

# 确认配置已生效
sudo nginx -T | grep "location /digit"
```

## 常见问题

### 问题 1：构建文件路径正确，但服务器上还是 404

**可能原因：**
- 文件没有正确上传到服务器
- nginx 配置中的路径不正确
- 文件权限问题

**解决方法：**
1. 确认服务器上的 dist 目录是最新的
2. 检查 nginx 配置中的 `alias` 路径是否正确
3. 检查文件权限

### 问题 2：本地构建正常，但服务器上资源路径不对

**可能原因：**
- 服务器上使用的是旧版本的构建文件
- 构建环境不同

**解决方法：**
1. 删除服务器上的旧 dist 目录
2. 重新上传新的 dist 目录
3. 确认上传的文件完整性

### 问题 3：nginx 配置看起来正确，但还是 404

**可能原因：**
- nginx 配置没有正确重载
- 有多个 nginx 配置文件冲突
- 使用了错误的 server 块

**解决方法：**
1. 检查是否有多个配置文件
2. 确认使用的是正确的 server 块
3. 使用 `nginx -T` 查看完整配置
4. 重启 nginx：`sudo systemctl restart nginx`

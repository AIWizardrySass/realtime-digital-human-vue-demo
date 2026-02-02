# 部署说明

## 构建项目

**重要：** 在部署前，请确保使用最新的配置重新构建项目：

```bash
# 清理旧的构建文件（可选）
rm -rf dist

# 重新构建
yarn build
```

构建后的文件会在 `dist` 目录下。

**注意：** 如果部署后资源文件（JS、CSS）出现 404 错误，通常是因为使用了旧版本的构建文件。请务必重新构建后再部署。

## Nginx 配置

### 1. 找到 dist 目录的绝对路径

首先确认构建后的 dist 目录位置：

```bash
# 在项目根目录执行构建
yarn build

# 查看 dist 目录的绝对路径
cd dist && pwd
# 例如输出：/home/user/realtime-digital-human-vue-demo/dist
```

### 2. 创建或编辑 nginx 配置文件

**方式 A：创建新配置文件（推荐）**

```bash
# 复制示例配置
sudo cp nginx.conf.example /etc/nginx/sites-available/digital-human

# 编辑配置文件
sudo nano /etc/nginx/sites-available/digital-human
```

**方式 B：编辑现有配置文件**

如果您的 nginx 使用 `/etc/nginx/nginx.conf` 或 `/etc/nginx/conf.d/default.conf`，可以直接编辑：

```bash
sudo nano /etc/nginx/nginx.conf
# 或
sudo nano /etc/nginx/conf.d/default.conf
```

### 3. 修改配置中的路径

在配置文件中找到这一行：

```nginx
alias /path/to/realtime-digital-human-vue-demo/dist/;
```

**替换为实际的 dist 目录绝对路径**，例如：

```nginx
alias /home/user/realtime-digital-human-vue-demo/dist/;
# 或
alias /var/www/digital-human/dist/;
```

**重要提示：**
- 路径必须是**绝对路径**（以 `/` 开头）
- `alias` 路径末尾必须有 `/`
- 确保该路径存在且有读取权限

### 4. 启用配置（仅方式 A 需要）

```bash
# 创建软链接（如果使用 sites-available）
sudo ln -s /etc/nginx/sites-available/digital-human /etc/nginx/sites-enabled/

# 检查配置语法是否正确
sudo nginx -t

# 如果测试通过，重载 nginx 配置
sudo nginx -s reload
```

## 访问地址

配置完成后，访问：
- `http://10.18.10.47/digit/`
- `http://your-domain.com/digit/`

## 快速验证步骤

部署后，请按以下步骤验证：

1. **检查构建文件是否正确**
   ```bash
   # 在本地执行
   ./check-build.sh
   ```

2. **确认文件已上传到服务器**
   ```bash
   # 在服务器上执行
   ls -la /path/to/realtime-digital-human-vue-demo/dist/assets/
   cat /path/to/realtime-digital-human-vue-demo/dist/index.html | grep assets
   ```

3. **测试 nginx 配置**
   ```bash
   # 在服务器上执行
   sudo nginx -t
   sudo nginx -s reload
   ```

4. **清除浏览器缓存并访问**
   - 按 `Ctrl+Shift+R` (Windows/Linux) 或 `Cmd+Shift+R` (Mac) 强制刷新
   - 或打开开发者工具，勾选 "Disable cache"

## 常见问题

### 错误：重新打包后还是不生效

**可能原因和解决方法：**

1. **文件没有正确上传到服务器**
   ```bash
   # 在服务器上检查文件时间戳
   ls -lh /path/to/realtime-digital-human-vue-demo/dist/assets/
   
   # 确认是最新的构建文件
   ```

2. **nginx 配置没有正确重载**
   ```bash
   # 检查配置语法
   sudo nginx -t
   
   # 重载配置
   sudo nginx -s reload
   
   # 如果重载不行，尝试重启
   sudo systemctl restart nginx
   ```

3. **nginx 配置路径不正确**
   ```bash
   # 查看当前生效的配置
   sudo nginx -T | grep -A 10 "location /digit"
   
   # 确认 alias 路径是正确的绝对路径
   ```

4. **文件权限问题**
   ```bash
   # 检查文件权限
   ls -la /path/to/realtime-digital-human-vue-demo/dist/assets/
   
   # 设置正确的权限
   sudo chown -R www-data:www-data /path/to/realtime-digital-human-vue-demo/dist
   sudo chmod -R 755 /path/to/realtime-digital-human-vue-demo/dist
   ```

5. **浏览器缓存**
   - 使用无痕模式访问
   - 或清除浏览器缓存

6. **查看 nginx 错误日志**
   ```bash
   # 实时查看错误日志
   sudo tail -f /var/log/nginx/error.log
   
   # 然后访问页面，查看具体错误
   ```

### 错误：open() "/etc/nginx/html/digit" failed (2: No such file or directory)

**原因：** nginx 使用了默认配置，没有正确设置文件路径。

**解决方法：**

1. **确认配置文件已正确应用**
   ```bash
   # 检查 nginx 配置语法
   sudo nginx -t
   
   # 查看当前生效的配置
   sudo nginx -T | grep -A 10 "location /digit"
   ```

2. **确认 dist 目录路径正确**
   ```bash
   # 检查 dist 目录是否存在
   ls -la /path/to/realtime-digital-human-vue-demo/dist
   
   # 检查 dist 目录下的文件
   ls -la /path/to/realtime-digital-human-vue-demo/dist/
   ```

3. **检查配置文件中的路径**
   - 确保 `alias` 路径是**绝对路径**
   - 确保路径末尾有 `/`
   - 确保路径指向的是 `dist` 目录（不是项目根目录）

4. **重新加载配置**
   ```bash
   sudo nginx -t && sudo nginx -s reload
   ```

### 错误：资源文件 404（如 `/assets/index-xxx.js` 找不到）

**原因：** 通常是因为：
1. 使用了旧版本的构建文件（在设置 `base: '/digit/'` 之前构建的）
2. nginx 配置中没有正确处理 `/assets/` 路径

**解决方法：**

1. **重新构建项目（推荐）**
   ```bash
   # 在项目根目录执行
   rm -rf dist
   yarn build
   
   # 然后将新的 dist 目录部署到服务器
   ```

2. **临时兼容方案：在 nginx 配置中添加 `/assets/` 处理**
   
   如果暂时无法重新构建，可以在 nginx 配置中添加：
   ```nginx
   # 处理 /assets/ 路径（兼容旧构建）
   location /assets/ {
       alias /path/to/realtime-digital-human-vue-demo/dist/assets/;
       expires 1y;
       add_header Cache-Control "public, immutable";
   }
   ```
   
   然后重载配置：
   ```bash
   sudo nginx -t && sudo nginx -s reload
   ```

3. **验证构建后的资源路径**
   ```bash
   # 检查构建后的 index.html 中的资源路径
   cat dist/index.html | grep assets
   
   # 应该看到类似：/digit/assets/index-xxx.js
   # 而不是：/assets/index-xxx.js
   ```

### 404 错误（其他情况）

如果访问资源文件出现 404，检查：

1. **访问路径是否正确**
   - ✅ 正确：`http://10.18.10.47/digit/`
   - ✅ 正确：`http://10.18.10.47/digit/assets/index-xxx.js`
   - ❌ 错误：`http://10.18.10.47/assets/index-xxx.js`（需要重新构建或添加兼容配置）

2. **检查文件是否存在**
   ```bash
   # 检查 dist 目录下的文件
   ls -la /path/to/realtime-digital-human-vue-demo/dist/
   ls -la /path/to/realtime-digital-human-vue-demo/dist/assets/
   ```

3. **检查文件权限**
   ```bash
   # 设置正确的文件权限（根据您的 nginx 运行用户调整）
   sudo chown -R www-data:www-data /path/to/realtime-digital-human-vue-demo/dist
   sudo chmod -R 755 /path/to/realtime-digital-human-vue-demo/dist
   ```

4. **查看 nginx 错误日志**
   ```bash
   # 实时查看错误日志
   sudo tail -f /var/log/nginx/error.log
   
   # 查看访问日志
   sudo tail -f /var/log/nginx/access.log
   ```

### 权限问题

如果出现 403 Forbidden：

```bash
# 设置正确的文件权限
sudo chown -R www-data:www-data /path/to/realtime-digital-human-vue-demo/dist
sudo chmod -R 755 /path/to/realtime-digital-human-vue-demo/dist
```

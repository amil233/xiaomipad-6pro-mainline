# 实机更新 liuqin 内核（不重装 rootfs）

## 结论

**可以。** rootfs 是持久的，内核更新只需要：

1. 安装与 boot.img 匹配的 `kernel-liuqin` RPM；
2. 把同一构建的 `boot.img` 刷到 `boot_a`；
3. 重启。

不需要重装 Fedora，也不需要重建 rootfs。

## 为什么需要 RPM

boot.img 只包含：

- kernel Image；
- liuqin DTB；
- initramfs。

它**不包含** `/usr/lib/modules/<release>`，也不更新
`/usr/share/liuqin/kernel.release`。stage 1 会检查：

```text
boot.img 的 expected release
        ==
rootfs 的 /usr/share/liuqin/kernel.release
```

不一致就进 rescue shell（根仍挂载，但不 switch_root、不标记 slot，
stage-1 telnet 保持可用）。所以必须同时更新两边：

```text
boot_a: boot.img（新 kernel + dtb + initramfs）
rootfs: kernel-liuqin RPM（modules + /usr/share/liuqin/kernel.release）
```

## CI 产物

测试 workflow 现在只上传一个 `boot.7z`，里面包含：

- `boot.img`
- `kernel-liuqin-<release>.aarch64.rpm`
- `build-info.json`

## 实机步骤

```sh
# 1. 在平板上解压 boot.7z
7z x boot.7z

# 2. 安装匹配的内核模块和 release marker
sudo dnf install --nogpgcheck ./kernel-liuqin-*.aarch64.rpm
# 或：
# sudo rpm -Uvh ./kernel-liuqin-*.aarch64.rpm

# 3. 在主机上刷同一构建的 boot.img
fastboot flash boot_a boot.img

# 4. 重启
fastboot reboot
```

如果当前 boot_a 已经是同一构建的 test boot.img，只需要装 RPM 后重启；
如果换了新的 boot.img，则 RPM 和 boot.img 必须来自同一次 CI run。

## 检查

启动后：

```sh
uname -r
cat /usr/share/liuqin/kernel.release
```

两者应一致；`/usr/lib/modules/$(uname -r)/modules.dep` 应存在。

## 注意

- 不要只刷 boot.img 或只装 RPM；两边必须匹配。
- 旧模块可以保留，也可以之后删除；stage 1 只检查当前 release。
- 这是正常的内核包更新流程，不是每次都要重装系统。

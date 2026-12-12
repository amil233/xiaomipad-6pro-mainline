# USB rescue: no UDC 与 sync_state pending

## 现象

stage 1 日志：

```text
critical: no UDC; stage-1 USB rescue is unavailable
```

同时有大量：

```text
sync_state() pending due to ...
```

## 结论

这不是 role-switch 写不进去，而是 **dwc3 根本没有 probe 到能注册 UDC 的状态**。

stage-1 initramfs 没有模块树，所以 USB 依赖链必须全部 built-in：

```text
usb@a600000 (dwc3)
  ├─ usb_1_hsphy        eUSB2 PHY
  │    └─ nxp_eusb2_repeater (I2C)
  │         └─ i2c5 / i2c-qcom-geni
  └─ usb_1_qmpphy       QMP combo PHY
```

原测试配置只打开了：

```text
CONFIG_PHY_QCOM_USB_SNPS_FEMTO_V2=y
CONFIG_PHY_QCOM_I2C_EUSB2_REPEATER=y
```

但 SM8475 用的是 **eUSB2 PHY**，对应：

```text
CONFIG_PHY_SNPS_EUSB2
```

arm64 defconfig 里它是：

```text
CONFIG_PHY_SNPS_EUSB2=m
CONFIG_I2C_QCOM_GENI=m
```

initramfs 里没有模块，所以：

- `usb_1_hsphy` 一直 deferred；
- `usb_1` 等 PHY，`sync_state()` pending；
- dwc3 不 probe，`/sys/class/udc` 为空；
- init 写 debugfs `mode=device` 也没有对象可写。

`CONFIG_PHY_QCOM_USB_SNPS_FEMTO_V2` 是旧 7nm femto PHY，不适用于这里，已删除。

## 修复

`liuqin/config/liuqin.config`：

```text
CONFIG_PHY_SNPS_EUSB2=y
CONFIG_I2C_QCOM_GENI=y
CONFIG_PHY_QCOM_I2C_EUSB2_REPEATER=y
```

并增加 CI 断言，防止又被 defconfig 的 `=m` 覆盖。

commit：

- `ed553e9476df`：配置 built-in
- `390f6408877f`：CI 断言

## 为什么 sync_state 会大量出现

`sync_state()` 是 provider 在“所有 consumer 都 probe 完”后才调用的。现在
`usb_1` 等 PHY、PHY 等 I2C/repeater，链路没有完成，就会看到 pending。

它是症状，不是根因；真正要看的是第一条 deferred：

```sh
dmesg | grep -E 'dwc3|usb@|usb_1|hsphy|qmpphy|eusb2|repeater|i2c|sync_state'
ls -l /sys/class/udc
```

如果修复后仍无 UDC，看：

- `usb_1_hsphy` 是否 probe；
- `nxp_eusb2_repeater` 是否在 i2c5 上 probe；
- `usb_1_qmpphy` 是否 probe；
- dwc3 是否进入 peripheral mode；
- debugfs `mode` 是否可写。

## init 侧的 role 逻辑

`initramfs/init` 仍然保留：

- 如果已有 UDC，直接绑定 gadget；
- 否则写 `/sys/kernel/debug/usb/*/mode` 为 `device`；
- 每秒重试 10 次；
- 再回退到 `/sys/class/usb_role/*/role`。

这次没有改这段逻辑；它之前失败是因为 dwc3 没有 probe，不是写 role 失败。

## 验证

修复后应看到：

```text
UDC <name> present
rescue gadget bound to <name>
USB ncm.usb0 ready at 192.168.7.2/24
development-only unauthenticated shell: telnet 192.168.7.2 2323
```

然后主机：

```sh
telnet 192.168.7.2 2323
```

如果仍然 no UDC，把上面 `dmesg | grep` 的输出保留下来；不要先怀疑
telnetd，先确认 `/sys/class/udc`。

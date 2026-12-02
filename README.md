# sing-box with V2Ray API

这个仓库模板每天检查 SagerNet/sing-box 的最新稳定版，并为 Linux amd64、arm64 重新构建，额外启用 with_v2ray_api。发布使用与上游相同的稳定版标签，例如 v1.14.6；压缩包名与 MCUI 的标准资产名一致。

## 稳定版跟踪

- 每天 03:17 UTC 查询 GitHub 上游 Releases 的 latest 稳定版。
- 只接受 v主版本.次版本.修订版本形式的标签，并再次检查 GitHub Release 的 draft/prerelease 字段，因此 alpha、beta、rc 等标签不会构建。
- 已有同标签的已发布版本会跳过。若目标仓库中存在同名草稿或预发布 Release，工作流会失败并要求先处理该 Release。
- 每次构建从 SagerNet/sing-box 对应标签检出源码，直接读取该版本的 release/DEFAULT_BUILD_TAGS 和 release/LDFLAGS。
- 上游默认标签包含 with_naive_outbound 时，构建会追加 with_purego，并从该版本 .github/CRONET_GO_VERSION 指定的 cronet-go 提交取出对应架构的 libcronet.so，与 sing-box 二进制一起打包。

## 手动运行

在 GitHub 仓库的 Actions 页面打开 Build sing-box (V2Ray API)，选择 Run workflow，并输入已发布的稳定版标签，例如 v1.14.6。工作流会拒绝不存在、未发布或预发布的标签；已经发布过的标签会跳过。

## 下载和安装

每个 Release 包含：

- sing-box-版本-linux-amd64.tar.gz
- sing-box-版本-linux-amd64.tar.gz.sha256
- sing-box-版本-linux-arm64.tar.gz
- sing-box-版本-linux-arm64.tar.gz.sha256

按节点架构下载压缩包和同名 .sha256 文件，先验证再解压：

~~~sh
sha256sum -c sing-box-1.14.6-linux-amd64.tar.gz.sha256
mkdir sing-box-package
tar -xzf sing-box-1.14.6-linux-amd64.tar.gz -C sing-box-package
sing-box-package/sing-box version
~~~

压缩包根目录含有可执行文件 sing-box；若上游默认启用了 Naive outbound，还会含有同架构的 libcronet.so。MCUI 会从归档中提取 sing-box 二进制。

在 MCUI 的 sing-box 内核卡片中，将自定义仓库设置为此仓库的 owner/repository，并选择与上游一致的版本。留空自定义包名即可使用标准资产名。如果 GitHub Release API 没有提供归档的 SHA-256 digest，可将同名 .sha256 文件中的 64 位摘要填入自定义 SHA-256 字段。

## 仓库根目录

GitHub 只会自动发现仓库根目录下的 .github/workflows。工作区中的 singbox_v2ray_api 目录有自己的 .git，因此应将这个目录作为独立 GitHub 仓库的工作树根目录推送；不要只把它作为 mcui 仓库中的普通子目录，否则其中的工作流不会自动运行。若复制到新仓库，请把本目录的全部内容（包括隐藏的 .github 目录）放在新仓库根目录。

## 本地构建

在 Linux 环境准备好与上游 go.mod 匹配的 Go 工具链，并将上游 sing-box 标签源码检出到本仓库的 sing-box 子目录后，可运行：

~~~sh
bash scripts/build.sh 1.14.6 amd64
bash scripts/build.sh 1.14.6 arm64
~~~

脚本会读取上游默认标签和链接器参数，检查 Go 构建信息中的 with_v2ray_api 标签，使用 V2Ray API 冒烟配置运行 sing-box check，并在 dist/ 生成归档及 SHA-256 文件。GitHub Actions 在原生 ubuntu-24.04-arm runner 上构建并检查 arm64 二进制，且会校验 runner 与目标架构一致。本地从 x86 Linux 交叉检查 arm64 时，才需要 QEMU/binfmt、arm64 glibc sysroot 和 QEMU_LD_PREFIX。

## 上游资料

- [sing-box 稳定版 Releases](https://github.com/SagerNet/sing-box/releases)
- [上游构建说明与 Naive outbound 要求](https://sing-box.sagernet.org/installation/build-from-source/)
- [V2Ray API 配置说明](https://sing-box.sagernet.org/configuration/experimental/v2ray-api/)

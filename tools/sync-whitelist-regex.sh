#!/usr/bin/env bash
# 同步白名单的**唯一来源**：打印「与 upstream（ypbin-admin）的分歧面」允许的文件正则。
#
# 谁在用：
#   1) `.github/workflows/sync-whitelist.yml`：校验 PR 里**改动的既有 admin 文件**都在白名单内；
#   2) `.github/workflows/upstream-sync.yml`：干跑 `merge upstream/main`，要求**冲突文件**都在白名单内
#      （2026-10-09 之前该工作流要求「必须无冲突」——但白名单策略本身就保证这些文件必然冲突，
#       于是这个检查在 main 上**恒红**、被当噪音；判据已改成"冲突 ⊆ 白名单"，见 SYNC.md 第二节）。
#
# 纪律：
#   * 本文件与 `SYNC.md` 第二节的清单必须保持一致（改了这里就改 SYNC.md，反之亦然）；
#   * 新增一项前先问「能不能用新文件/新模块实现」；只能改既有文件时才加，并在 SYNC.md 写明理由与代价；
#   * 逐项是**精确路径正则**（`^…$` 锚定，不是前缀匹配）。
set -euo pipefail


# ---------------------------------------------------------------------------
# 2026-11-21 清理：**15 条死条目**已移除（文件在 `main` 与 `upstream/main` 两侧都不存在）。
#
# 为什么必须清：白名单的两个判据（`--diff-filter=MDR upstream/main...HEAD` 与干跑合并的冲突集）
# 都不可能命中「两侧都不存在」的路径 ⇒ 这些条目**永远不会生效**，只会让条目计数虚高
# （本次实测 68 条里 15 条是死的，占 22%），评审时逐条核对的成本全落在噪音上。
#
# 为什么它们当初会被加：都是「删除既有文件」「重命名」类条目（消费 starter 4.0.0/4.1.0 把
# 本仓自建实现上收到基座，即 SYNC.md 第二节第 25–34 / 38–46 项）——文件删了、白名单没跟着删。
#
# 它们对应的历史决策记录仍完整保留在 `SYNC.md` 第二节（按批次登记），此处只删「永不命中的正则条目」。
# 若上游将来**重新引入**这些文件，再按当时的分歧理由重新登记本条即可。
#
# 已移除（15 条）：
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/config/InternalProperties.java
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/log/IdentityHeaderLogUserProvider.java
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/log/RemoteLogAutoConfiguration.java
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/log/RemoteLogDao.java
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/provider/MicroserviceTenantAutoConfiguration.java
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/provider/MicroserviceTenantProvider.java
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/tracking/RemoteTrackAutoConfiguration.java
#   · ypbin-common/src/main/java/cn/ypbin/admin/common/tracking/RemoteTrackEventSink.java
#   · ypbin-common/src/test/java/cn/ypbin/admin/common/log/RemoteLogDaoTest.java
#   · ypbin-common/src/test/java/cn/ypbin/admin/common/log/RemoteLogWiringTest.java
#   · ypbin-common/src/test/java/cn/ypbin/admin/common/log/SystemRemoteLogIngestClientTest.java
#   · ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/api/constant/InternalTokenConstants.java
#   · ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/api/feign/config/InternalTokenFeignConfiguration.java
#   · ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/config/InternalTokenGuardInterceptor.java
#   · ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/config/InternalTokenGuardWebConfig.java
#
# 自检：`bash tools/sync-whitelist-regex.sh --self-check` 会在出现死条目时以非零码退出
# （CI 已接入，见 .github/workflows/sync-whitelist.yml 的「白名单条目自检」步骤）。
# ---------------------------------------------------------------------------

ALLOWED='^('
ALLOWED+='pom\.xml|'
ALLOWED+='ypbin-service/pom\.xml|'
ALLOWED+='ypbin-service-api/pom\.xml|'
ALLOWED+='deploy/install\.sh|'
ALLOWED+='\.github/workflows/ci\.yml|'
ALLOWED+='deploy/docker-compose\.yml|'
ALLOWED+='deploy/nacos/ypbin-gateway\.yaml|'
# 第 23 项（2026-10-14 加）：xxl-job 3.5.0 **成对升级**要求执行器 AccessToken 必填
# 且与 admin 中同名 AppName 一致；该键位于 admin 侧 Data ID ypbin-system.yaml 的 xxl-job 段，
# 无法用新文件表达（Spring 配置按 Data ID 加载）。理由与代价见 SYNC.md 第二节。
ALLOWED+='deploy/nacos/ypbin-system\.yaml|'
ALLOWED+='deploy/\.env\.example|'
ALLOWED+='docs/microservice-deployment\.md|'
ALLOWED+='ypbin-architecture-tests/src/test/java/cn/ypbin/admin/arch/SourceConventionTest\.java|'
# 第 10 项（2026-09-27 加）：修 admin 既有代码里的**缺陷**，无法用新文件实现
# （问题就在该方法「每次调用新建 HttpClient 且未指定协议版本」那一行上）。理由与代价见 SYNC.md 第二节。
ALLOWED+='ypbin-service/ypbin-ai/src/main/java/cn/ypbin/admin/ai/service/impl/AiModelConfigServiceImpl\.java|'
# 第 76–77 项（2026-11-22 加）：聚合取值收敛（`AggregateValueReader`）。
# AI 统计/用量两个实现类原本各有一份私有 `toLong`（其中一档 Long.parseLong 无 try），
# 收敛到 ypbin-common 的单一实现后，这两个**既有文件**的方法体必然与上游不同。
# 无法用新文件表达：被替换的是既有方法的调用点；`AggregateValueReader` 本身是新文件（不受限）。
# 代价：上游若改这两处的统计逻辑，同步时按语义合并——采纳上游演进 + 保留统一取值口径。
ALLOWED+='ypbin-service/ypbin-ai/src/main/java/cn/ypbin/admin/ai/service/impl/AiStatsServiceImpl\.java|'
ALLOWED+='ypbin-service/ypbin-ai/src/main/java/cn/ypbin/admin/ai/service/impl/AiUsageServiceImpl\.java|'
# 第 11–17 项已于 2026-10-27 **移除**：站内信/邮件端点已下沉到 admin
# （admin 补齐 sendInboxMessage/sendMail，两仓该组文件逐字节一致），
# 故 ISystemClient / ISystemClientFallback / SystemClientImpl / SysMessageMapper
# 不再需要白名单。今后若要给契约加端点，**先改 admin 再同步**，不要在本仓分叉。
# 第 37 项（2026-10-19 加，#87 脱敏口径统一同步）：本文件在 admin 里由 admin 新增（#87 修复），
# 本仓同步时因 `SystemClientImpl` 构造器比 admin 多两个依赖（`SysMessageMapper`/`MailService`，
# 本仓独有的站内信/邮件内部端点）而**必须不同** ⇒ 与 upstream 构成 add/add 冲突。
# 为什么不能用新文件表达：被测类构造器签名不同，测试的构造参数必须跟随本仓实现。
# 第 18 项（2026-09-29 加）：README 整体重写为 IoT 版（M-6）。
# 无法用新文件实现：GitHub 默认渲染 README.md；而 README 的能力清单属**对外陈述**，
# 与实际不符不能用「另写一份」补救。代价：上游常改 README ⇒ 下次同步必然冲突，整体取本仓版本。
ALLOWED+='README\.md|'
# 第 19 项（2026-09-29 加）：补 identity 入口侧密钥（#6b 部署阻塞面）。
# 问题就**在这一行**——`ypbin.security.identity.enabled=true` 必须同时给出 trusted-source-token，
# 否则 starter 3.6.0 起启动失败；新增文件无法表达「给既有键补一个兄弟键」。
ALLOWED+='deploy/nacos/ypbin-common\.yaml|'
# 第 20 项（2026-10-01 加）：网关配置随源码发布（routes/exclude 等）。
# ⚠️ 2026-10-08 更正：当时"nacos 3.x 服务端脚本化读写 API 已移除（全 404）"的理由**不成立**——
# v1 全 404，但 v3 admin API 读写均可用（工具见 tools/set-nacos-flag.py）。是否回退到 Nacos 待评估。
ALLOWED+='ypbin-gateway/src/main/resources/application\.yml|'
# 2026-10-09 移除 2 个**死条目**（`deploy/sql/007-iot-data.sql` 与
# `deploy/sql/migration/2026-10-05-iot-platform-alert-schema.sql`）：这两份文件在
# upstream/main **不存在**（git ls-tree 922d0d50 deploy/sql/ 只有 001–005 + 2026-09-17 迁移），
# 而两个门禁的判据都是「与 upstream 的差异」⇒ 它们永远不会被命中，留着只会让白名单计数虚高。
# 第 21 项（2026-10-12 加）：CHANGELOG.md 要记录本批 deploy/IoT 改动（发布台账/对外门面），
# 无法用新文件表达——GitHub 渲染与发布流程都只认根 `CHANGELOG.md`，另写一份不会被看到。
# **代价如实登记**：与 upstream 该文件冲突时整体取本仓版本（同 README.md 的处理方式）。
ALLOWED+='CHANGELOG\.md|'
# 第 24 项（2026-10-15 加）：SSE 实时流必须关闭 nginx 代理缓冲，否则事件会被攒在
# proxy buffer 里、用户看到「实时流不动」。问题就在既有的 /api/ location 上（无缓冲 = 改这个文件），
# 无法用新文件表达。代价：与 upstream 该文件冲突时按语义合并（保留 SSE 三行 + 采纳上游其它改动）。
ALLOWED+='deploy/nginx-microservice\.conf|'
# ---------------------------------------------------------------------------
# 第 25–34 项（2026-10-18 加）：**全量切到 ypbin-starter 4.0.0 官方能力**（issue #289/#290，
# 用户明确要求「不用考虑兼容旧的服务，全部按新版重构」）。
# 这一批的共同点：被删/被改的都是**admin 既有文件**（fork 继承），下沉能力的替代物在 starter 里，
# 无法用「新建文件」表达；删掉它们正是「消除重复」的**唯一**做法（保留 = 与上游继续各写一份）。
# **代价如实登记**：这 10 个文件上游若再改动，同步时会以 modify/delete 或文本冲突暴露，
# 处置方式统一为「**采纳上游的演进，并把同样的下沉再删一次**」——因为本仓的删除理由（已下沉到
# starter）对上游同样成立，正确解是上游也删（见下方各条备注）。
# ---------------------------------------------------------------------------
# 内部凭证：自建拦截器/过滤器/常量/Feign 配置 → starter 的 InternalTokenGuardAutoConfiguration
# + CloudFeignAutoConfiguration 全局携带（配置键 ypbin.security.internal-token.* / ypbin.cloud.feign.*）。
# 租户来源：自建 Provider/自动装配 → starter 的 IdentityTenantProvider（4.0.0 新增）。
# ⚠️ imports 文件是**部分编辑**（只删 MicroserviceTenantAutoConfiguration 一行，保留 RemoteLog/RemoteTrack）。
ALLOWED+='ypbin-common/src/main/resources/META-INF/spring/org\.springframework\.boot\.autoconfigure\.AutoConfiguration\.imports|'
# 随上面删除而必须同步的**连带更新**（去掉 @EnableConfigurationProperties(InternalProperties)、
# 改一处引用注释、Feign 客户端去掉 configuration 属性）。
# 第 36 项（2026-10-18 加，#87 脱敏口径统一）：admin 的 SysConfigServiceImpl#toResp 用「2 个精确键 + 置空 ""」
# 实现列表页脱敏，与 internal 端点的「6 个后缀 + ****末4位」判据不同 ⇒ 存在「internal 打码、列表页返回明文」
# 的**真实泄露面**。修复必须改这个既有方法（脱敏判据与形态要从这里切到 ConfigValueMasker，
# 无法用新文件表达「换掉既有方法的脱敏实现」）；同时该类的 createConfig/updateConfig/updateGroup 三条
# 写路径要加「掩码值不落库」守卫（否则列表页回显掩码后保存会把真实密钥覆盖成 ****abcd）。
# ConfigValueMasker 与其 3 个测试是**新文件**，不在白名单内（新文件不受限）。
# **代价如实登记**：该文件上游若再改脱敏逻辑，同步时按语义合并——正确处理是「采纳上游演进 + 保留
# 指向 ConfigValueMasker 的单一判据」，而非恢复旧的精确键清单（那会重新引入泄露面）。
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/service/impl/SysConfigServiceImpl\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/SystemServiceApplication\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/provider/DbLogProviders\.java|'
# ---------------------------------------------------------------------------
# 第 38–46 项（2026-10-18 加）：消费 starter 4.1.0 的 **starter #100**
# （日志/埋点跨服务上报的自动配置与落库实现上收到基座）。
# 这一批被删/被改的都是 **admin 既有文件**：本仓原有一套自建的
# 「上报自动配置 + 上报用 LogDao/TrackEventSink」，starter 4.1.0 把它们上收到基座后
# 正确形态是「本仓只留 2 个 SPI 实现 + 1 个注册 SPI 的自动配置」。
# 无法用「新建文件」表达，因为要表达的是**删除既有实现**（保留 = 与上游继续各写一份重复实现）。
# **代价如实登记**：这 9 个文件上游若再改动，同步时会以 modify/delete 或文本冲突暴露；
# 处置方式统一为「采纳上游的演进，并把同样的上收再落一次」——本仓的删除理由（已上收到 starter）
# 对上游同样成立，正确解是上游也删。
# ---------------------------------------------------------------------------
# 删除的自建自动配置与实现（4 个主源码类）
# 连带更新：identity provider 的注释改指新装配；LoginEventTracker 注释；两个既有单测随实现迁移
ALLOWED+='ypbin-auth/src/main/java/cn/ypbin/admin/auth/service/LoginEventTracker\.java|'
ALLOWED+='ypbin-auth/src/test/java/cn/ypbin/admin/auth/log/AuthLogIngestTest\.java|'
# 第 47 项（2026-10-19 加）：`RemoteLogDaoTest.java` 的**重命名**（R086）——
# 随 starter #100 把「上报实现」从自建 LogDao 换成 SPI 实现，该测试的被测对象同步改名
# （`SystemRemoteLogIngestClientTest`），断言口径逐条保留。Git 按重命名记录（R086），
# 但 Sync Whitelist 门禁比对的是**新路径**，故新名字必须单独登记（旧名字条目保留，
# 因为上游若删除/改动旧文件仍要命中白名单）。
# 第 49–54 项（2026-10-19 加）：补齐 admin #88 的 5 处漏同步（iot 是 admin fork）。
# 这些是「admin 已修、iot 未跟随」的真实缺口，不是刻意分歧；改动只能落在既有文件上：
#   - `AdminConstants`：删 3 个零引用死常量 + 通配权限码改引用 starter 的
#     `StpPermissionAdapter.SUPER_ADMIN`（同一契约两个定义点，漂移即静默越权/漏权）；
#   - `AiEmbeddingConfigResolverImpl`：`orElse(1L)` 静默回退默认租户改为显式失败
#     （与同模块 Chat resolver 同口径，属「禁静默降级」红线）；
#   - 4 个 auth 类：登录开关配置键此前各自 `private` 重复定义（改一处漏一处只会让某入口
#     静默失效），收敛到新文件 `LoginConfigKeys`（新文件不受白名单限制）。
# 为什么不能用新文件表达：问题就在这些既有类的方法体/常量定义上。
ALLOWED+='ypbin-auth/src/main/java/cn/ypbin/admin/auth/controller/CaptchaController\.java|'
ALLOWED+='ypbin-auth/src/main/java/cn/ypbin/admin/auth/controller/SmsLoginController\.java|'
ALLOWED+='ypbin-auth/src/main/java/cn/ypbin/admin/auth/service/AuthService\.java|'
ALLOWED+='ypbin-auth/src/main/java/cn/ypbin/admin/auth/service/PhoneLoginStrategy\.java|'
ALLOWED+='ypbin-common/src/main/java/cn/ypbin/admin/common/constant/AdminConstants\.java|'
# ---------------------------------------------------------------------------
# 第 54 项（2026-10-20 加，#303 登录 401 修复）：auth 的 Nacos 模板
#   · 本仓显式开启 ypbin.sse.enabled（上游 admin 刻意不配 = 保持默认 false），属**真实语义差异**，
#     保留本仓行为不动（改动会改变运行时装配，需单独评估）；
#   · 上游把 ypbin.cloud.feign.trusted-source-token 在本文件重复声明一次，本仓靠 ypbin-common.yaml
#     继承同串值，故未重复声明。
# 为什么不能用新文件表达：issue #303 的修复（identity.enabled=false）必须落在该既有模板文件里。
ALLOWED+='deploy/nacos/ypbin-auth\.yaml|'
ALLOWED+='ypbin-service/ypbin-ai/src/main/java/cn/ypbin/admin/ai/core/AiEmbeddingConfigResolverImpl\.java|'
# ---------------------------------------------------------------------------
# 第 55 项（2026-10-27 补登记，**漏登记**）：admin 基座迁移
#   本仓 2026-10-24 的 `553abb47` 把它修成「授权按 auth_code 反查真实 id」。修复本身**已反哺上游**
#   （admin@337d42b 起该文件两仓逐字节一致），但白名单条目一直没加 ⇒ `Sync Whitelist` 门禁在
#   main 上**恒红**（24 个真实改动的既有文件里 23 个在册、只漏它一个）。
# 为什么不能用新文件表达：修复必须落在该既有迁移脚本里（已上线库要单独执行它）。
# 代价：上游若再改这份迁移，同步时**整体取本仓版本**（含上方那段 auth_code 反查理由）。
ALLOWED+='deploy/sql/migration/2026-10-23-space-management\.sql|'
# 第 47 项（2026-11-03 加）：SKILL.md 是 fork 同步纪律的载体（RED-11 白名单铁律、漏登记/计数漂移案例）。
# 上游也维护该 skill 文档，但本仓独有的「同步白名单」章节必须保留，无法用新文件表达（skill 按固定路径加载）。
# 代价：与 upstream 该文件冲突时按语义合并——保留本仓白名单章节 + 采纳上游其它规范更新。
ALLOWED+='.claude/skills/ypbin-admin-dev/SKILL\.md|'
# ---------------------------------------------------------------------------
# 第 56–65 项（2026-11-10 加）：用户自助注册（admin `feat/user-register` 同源功能）。
# 本功能是一条跨 auth → system 的完整链路，无法用「新文件」绕开既有契约：
#   · system-api 的内部 Feign 契约（ISystemClient / Fallback）必须加注册端点；
#   · system 侧的用户服务与内部端点实现必须落注册逻辑（租户/角色/查重/密码策略只有它有数据源）；
#   · auth 侧登录入口要加公开的 /register（网关白名单）并复用登录收尾；
#   · 系统参数种子与网关放行只能改既有文件（配置按 Data ID / 文件整体加载）。
# 新增文件（RegisterConfigKeys / UserRegisterReq / RegisterReq / 三个测试 / 两个 SQL）不受白名单限制。
# **代价如实登记**：这些文件上游合入同一功能后，同步时应「采纳上游 + 删除本组条目」，
# 而不是长期各写一份；冲突处置按语义合并（注册逻辑以 admin 为准）。
ALLOWED+='ypbin-auth/src/main/java/cn/ypbin/admin/auth/controller/AuthController\.java|'
ALLOWED+='ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/api/feign/ISystemClient\.java|'
ALLOWED+='ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/api/feign/ISystemClientFallback\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/feign/SystemClientImpl\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/service/SysUserService\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/service/impl/SysUserServiceImpl\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/test/java/cn/ypbin/admin/system/service/impl/SysUserServiceImplDeptScopeTest\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/test/java/cn/ypbin/admin/system/service/impl/SysUserServiceImplOnlineUserTest\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/test/java/cn/ypbin/admin/system/service/impl/SysUserServiceImplTenantIgnoreTest\.java|'
ALLOWED+='ypbin-auth/src/test/java/cn/ypbin/admin/auth/service/AuthServiceLogoutTest\.java|'
ALLOWED+='deploy/sql/002-data\.sql|'
# ---------------------------------------------------------------------------
# 第 67–75 项（2026-11-15 加）：公告按客户端投放（多选）。
# 功能只能落在既有的公告实体/查询/请求/响应/服务/控制器与客户端服务上：
#   · `sys_notice` 新增 `client_ids` 列，结构基线是既有 `001-schema.sql`（新迁移/回滚文件本身不受限）；
#   · 持久化字段必须在既有 `SysNotice` 实体及其 DTO 上（字段全程同名，另建旁路实体会与上游形成两份模型）；
#   · 列表过滤与保存归一化是既有 `SysNoticeServiceImpl` 的方法体改动；
#   · 客户端选项必须复用 `SysClientService`（`ClientResp` 不含状态，无法在控制器侧筛选启用项）。
# 为什么不能用新文件表达：公告的读写入口、实体映射与客户端读取路径都已存在，另起一套就是与上游同功能重复实现。
# **代价如实登记**：这些文件上游若再改公告/客户端逻辑，同步时按语义合并——正确解是「采纳上游演进 + 保留
# 本仓的 client_ids 增量」；上游合入同功能后应「采纳上游 + 删除本组条目」，回归零分歧。
ALLOWED+='deploy/sql/001-schema\.sql|'
ALLOWED+='ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/entity/SysNotice\.java|'
ALLOWED+='ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/model/query/NoticeQuery\.java|'
ALLOWED+='ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/model/req/NoticeSaveReq\.java|'
ALLOWED+='ypbin-service-api/ypbin-system-api/src/main/java/cn/ypbin/admin/system/model/resp/NoticeResp\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/service/impl/SysNoticeServiceImpl\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/controller/SysNoticeController\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/service/SysClientService\.java|'
ALLOWED+='ypbin-service/ypbin-system/src/main/java/cn/ypbin/admin/system/service/impl/SysClientServiceImpl\.java|'
ALLOWED+='ypbin-service-api/ypbin-system-api/pom\.xml|'
ALLOWED+='ypbin-service/ypbin-system/src/test/java/cn/ypbin/admin/system/provider/LogAsyncWiringTest\.java|'
ALLOWED+=')$'

# 正常模式：打印正则（供 workflow 的 ALLOWED="$(bash tools/sync-whitelist-regex.sh)" 消费）。
# --self-check 模式不打印正则，避免污染自检输出（也不希望有人把它当正则用）。
if [ "${1:-}" != "--self-check" ]; then
  printf '%s' "$ALLOWED"
fi

# ---------------------------------------------------------------------------
# `--self-check`：检查白名单本身没有「永不生效」的死条目。
#
# 判据：每个条目对应的文件必须存在于 **`main` 或 `upstream/main` 之一**。
# 两侧都不存在 ⇒ 两个门禁（MDR 候选集 / 干跑合并冲突集）都不可能命中它 ⇒ 条目纯噪音。
#
# 为什么需要（2026-11-21 实测）：68 条里 15 条是死的（占 22%），全来自「删除/重命名既有文件」类
# 决策（消费 starter 4.0.0/4.1.0 把自建实现上收到基座）——文件删了、白名单没跟着删，
# 结果计数虚高、评审逐条核对时大量误判。本模式把这条纪律变成机器检查。
#
# 用法：bash tools/sync-whitelist-regex.sh --self-check
#   0 = 全部条目有效；1 = 存在死条目（CI 判红）；2 = 环境不满足（不在 git 仓内）
# ---------------------------------------------------------------------------
if [ "${1:-}" = "--self-check" ]; then
  cd "$(dirname "$0")/.." || exit 2
  git rev-parse --git-dir >/dev/null 2>&1 || { echo "::error::--self-check 需要在 git 仓库内运行" >&2; exit 2; }

  # 逐条拆出「可选文字路径」（把正则里的转义去掉）
  IFS='|' read -r -a _entries <<< "${ALLOWED#^(}"
  _last=${#_entries[@]}
  _dead=()
  _checked=0
  for _raw in "${_entries[@]}"; do
    _checked=$((_checked + 1))
    [ "$_checked" -eq "$_last" ] && continue          # 末尾是 ")$"
    _path=${_raw//\\/}
    [ -z "$_path" ] && continue
    [ -e "$_path" ] && continue                        # 存在于工作树（= main）
    git cat-file -e "upstream/main:$_path" 2>/dev/null && continue
    _dead+=("$_path")
  done

  if [ "${#_dead[@]}" -gt 0 ]; then
    echo "::error::同步白名单存在 ${#_dead[@]} 条死条目（文件在 main 与 upstream/main 两侧都不存在，永远不会命中）：" >&2
    printf '  · %s\n' "${_dead[@]}" >&2
    echo "处置：确属历史「删除/重命名」决策的，直接删条目并在 SYNC.md 保留批次记录；" >&2
    echo "      上游将来重新引入这些文件的，再按当时理由重新登记。" >&2
    exit 1
  fi
  echo "OK：白名单 ${#_entries[@]} 项全部有效（无死条目）"
  exit 0
fi

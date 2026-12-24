# starter 4.6.0 升级回归清单（ypbin-iot 本仓结论）

> 升级背景：`ypbin-starter` 4.4.0 → 4.6.0（4.5.0 平台/安全收口 + 4.6.0 功能增强）。
> 本清单记录 IoT 仓的代码级核对结论与部署后验收动作；部署验收时逐条确认。

## 1) 平台基线

- 根 `pom.xml`：`spring-boot.version=4.2.1`、`spring-ai-bom=2.1.1`、`spring-cloud-dependencies=2026.0.1`，
  `ypbin-starter=4.6.0`；`ypbin-system-api` 已删除硬编码 openfeign 5.0.4。
- 依赖树应解析 Spring Boot 4.2.1 / spring-core 7.1.x / openfeign 5.1.1。
- 本地 `mvn clean verify` 与 CI（含编译、测试、架构门禁）通过。

## 2) 租户 INSERT 兼容层已移除

- 4.4.0 引入的 `TenantInsertCompatibilityConfiguration` 与 IT 专用 `CompatTenantLineHandler` 已删除；
  starter 4.4.1+ 的 `StrictTenantLineInnerInterceptor` 已内置「显式 tenant_id 与上下文一致则不重复追加、
  不一致则 fail-closed」语义。
- IoT 集成测试改为直接装配 `StrictTenantLineInnerInterceptor(new DefaultTenantLineHandler(...))`，
  与生产形态一致；不得再恢复旧兼容层。
- 同批清理：`IotEventLogMapper`、`IotDeviceMapper`、`IotDeviceTagMapper`、`IotDeviceGroupMemberMapper`、
  `IotTwinPointBindingMapper`、`IotAlertRulePointMapper`、`IotAlertInstanceMapper`、
  `IotAlertNotificationMapper`、`IotDeviceImportRowMapper`、`IotMqttIngestReceiptMapper` 的批量 INSERT
  去掉显式 `tenant_id`，统一由当前租户上下文的租户拦截器注入（多行显式值在严格拦截器下会 fail-closed）。
  处于 `executeIgnore` 的批量写（如维护窗口、影子、平台告警）保留显式租户值。
- 部署后验收：显式携带当前租户 `tenant_id` 的 INSERT 正常；跨租户显式写入被拒绝；UPDATE 改租户列被拒绝。

## 3) SSE 断线补推（4.6.0 新能力，已对接）

- 服务端：`IotRealtimeController /realtime/stream` 读取 `Last-Event-ID` 请求头并传入
  `IotRealtimeService.subscribe(lastEventId)` → starter `SseEmitterManager.connectAll(audiences, lastEventId)`；
  补推由 starter 的 `SseEventStore` 完成（默认开启，每 audience 100 条，空闲 30 分钟淘汰）。
- 前端：`ypbin-iot-ui` 的 `api/iot/realtime.ts` 解析事件 `id:` 并在重连请求头携带 `Last-Event-ID`；
  `IotRealtimeServiceTest` 与前端 realtime 单测覆盖游标传递。
- 配置：`deploy/nacos/ypbin-iot.yaml` 显式配置 `ypbin.sse.event-store.enabled=true`、
  `capacity-per-audience=100`，并保留 `register-endpoint: false`（不暴露 starter 通用订阅端点）。
- 部署后验收：断线重连携带 `Last-Event-ID` 能收到积压的 `latest/device-status/alert` 事件；
  事件 ID 不连续时按 starter 契约回放有界缓冲；多实例滚动发布注意 codec 协议 id 一致。

## 4) 日志异步执行器（4.5.0）

- `LogEventListener` 改用 log 模块自管的有界执行器（线程名 `ypbin-log-*`，配置
  `ypbin.log.async*`），不再依赖宿主 `@EnableAsync`。
- 本仓 `LogAsyncWiringTest` 已更新为断言 `LogExecutorHolder` 与 `ypbin-log-*` 线程。
- 部署后验收：操作日志落库不在业务线程；日志采集/告警若按线程名前缀过滤，改用 `ypbin-log-*`。

## 5) 数据增强与网关默认开关（4.6.0）

- `BlockAttackInnerInterceptor`（防全表更新/删除）、`OptimisticLockerInnerInterceptor` 默认开启；
  当前 IoT 实体无 `@Version`，不触发乐观锁；部署前对批量更新/删除做回归。
- `ypbin.data.slow-sql.threshold-ms: 1000` 已显式配置（超阈值 WARN，可上报 `ypbin.data.sql.slow` 指标）。
- 网关 `ypbin.gateway.access-log.enabled: true` 显式开启（method/path/status/耗时/request id）；
  日志量/敏感路径按需调整。
- 安全响应头默认 `nosniff` / `X-Frame-Options: SAMEORIGIN` / `Referrer-Policy`；
  如 IoT 页面被跨源 iframe 嵌入，需在服务配置覆盖 `ypbin.web.security-headers.headers`。
- `RequestIdMdcFilter` 默认开启；如日志需要链路 ID，确认日志 pattern 引用 MDC 键 `requestId`。

## 6) 其他 4.5.0 行为变更（部署回归）

- `ypbin.xxl-job.glue-enabled` 默认 false（IoT 使用 `@XxlJob` Bean 任务，无影响）。
- `ypbin.ai.enabled=false` 现在对 AI 全部子模块生效；IoT 部署 `ypbin-ai.yaml` 显式 `enabled: true`。
- i18n `LocaleResolver`、RepeatableRead 表单参数、上传扩展名白名单、Feign 业务错误透传、
  路径归一化、日志脱敏、多级缓存失效订阅等按 admin 的同口径清单回归。
- `ypbin.cache.batch-delete.scan-count` / `cache.load-wait-timeout` 等新配置保持默认；使用批量缓存时再调优。

## 7) 已清理的过时内容

- 根 README 的 Spring Boot 徽章/文案从 4.1.x 更新为 4.2.x；`docs/DEPLOY-BACKEND.md` 等版本口径更新。
- 网关配置中过时的 `spring.cloud.compatibility-verifier.enabled=false` 及旧注释已删除
  （Boot 4.2.1 + Spring Cloud 2026.0.1 已对齐）。
- `docs/starter-4.4.0-regression.md` 标注为历史升级记录；当前以本文件为准。

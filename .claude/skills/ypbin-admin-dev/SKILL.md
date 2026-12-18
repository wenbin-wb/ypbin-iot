---
name: ypbin-admin-dev
description: ypbin-iot 后端开发与合规审计。新增/修改 Controller、Service、Entity、DTO、Mapper，审查 Java 代码，或同步 admin 上游时使用。
---

# ypbin-admin-dev — ypbin-iot 后端规范

本仓是 `ypbin-admin` 的 fork，主推微服务（`main`）：`ypbin-common`、`ypbin-gateway`、`ypbin-auth`、`ypbin-service/ypbin-{system,ai,iot,...}`、`ypbin-service-api/ypbin-{system,ai,...}-api`。单体（`boot`）用 `UserContext`/`LoginHelper`；微服务用 `IdentityContext`，跨服务走 Feign。`auth` 排除 `starter-data`，只能引用 api 层视图类型；`ai` 自有 `ai_*` 表，不访问 system 表。

作者署名 `wenbin`。本机验证用 Maven ≥ 3.9（`~/tools/apache-maven-3.9.16/bin/mvn`），改完跑受影响模块测试；架构门禁 `mvn -B -pl ypbin-architecture-tests -am test`。

## 已由门禁强制（不要再在文本里重复，改完直接跑）

| 门禁 | 强制内容 |
|---|---|
| `CodingRulesTest` | 禁 `printStackTrace`/`System.out`；`@Transactional` 显式 `rollbackFor`；禁字段注入；`service/impl` 不依赖 `provider` |
| `SourceConventionTest` | 禁内联全限定名；集合用 `List.of/Map.of/Set.of`；`@Data` 仅限配置绑定；禁 `Enum.ordinal()`；循环内禁 DB/RPC；实体继承需合规或显式例外；禁空 catch；日志保留异常堆栈；契约模块不引用持久化实体；不硬编码 starter 版本；`@CacheEvict` key 与 `SysCache` 常量一致 |
| `ClassJavadocConventionTest` | 每个顶层类型都有带 `@author wenbin` + `@since yyyy-MM-dd` 的类级 Javadoc；主源码保留标准 Apache-2.0 license 头 |
| `IotSeamConventionTest` / `IotMapperAnnotationXmlGateTest` / `IotThingModelDraftGuardTest` / `ModulePublishingTest` / `PwdChangeKeyContractTest` | 可替换端口不加 `@Component`；Mapper 注解 SQL 可解析；物模型写入口先校验草稿；门禁模块发布边界；改密会话键一致 |
| `Sync Whitelist` 工作流 | 改既有 admin 文件必须在白名单；条目自检、SQL 等价、配置键等 |

同步白名单的唯一权威是 `tools/sync-whitelist-regex.sh`，条目数与理由不要在别处再维护一份。合并 `upstream/main` 前先跑 `bash tools/sync-whitelist-regex.sh --self-check` 和与 CI 同判据的检查（`sync-whitelist.yml` 内联命令）。能新文件/上游修复就不进白名单；只能改既有文件时当场登记。

## 判断性规范（机器抓不到，靠人）

1. **字段全程同名**：DB 列、实体字段、DTO、JSON 同一个名字（MyBatis 下划线↔驼峰转换不算改名）。不要用 `@Mapping`/setter 修正命名分歧，直接改字段或列名。多表查询后的结构组装允许。
2. **不掩盖失败**：不空 catch、不失败回退默认值、不把异常吞成空列表。可预期业务错误抛 `BusinessException`；批量操作允许单条失败不阻断，但必须记 error 日志。空 catch 与吞堆栈由门禁抓；其余语义仍按本条审。
3. **HTTP/JSON 契约**：JSON 接口一律 `R<T>`，错误抛异常交给 `GlobalExceptionHandler`，不用 `ResponseEntity.status(4xx/5xx)` 自定义语义。**例外**：二进制/流式下载端点可用 `ResponseEntity`（200/206/304、`Content-Disposition`），但不能拿它返回 JSON 错误。
4. **Long 与时间**：starter 全局已把 Long/BigInteger/BigDecimal 序列化为字符串，字段级 `@JsonSerialize(ToStringSerializer)` 不再需要（历史保留无害）。新代码时间字段用 `LocalDateTime`，不新增裸 `java.util.Date`；兼容旧数据读取时才允许 `instanceof Date` 这类桥接。
5. **注释写自身职责**：类/字段/方法注释描述后端职责；不要用前端框架名、前端字段名解释后端字段。说明跨端行为契约（如 SSE 帧）时可以提“客户端”，但别写 `vben`/`RouteRecordRaw`。
6. **admin 只放业务**：框架级、基础设施级、跨项目可复用能力应沉 `ypbin-starter`；发现 starter 缺陷先反馈，不在本仓写绕开逻辑。fork 里发现的 admin 缺陷优先反哺上游，再同步回来。
7. **Controller 边界**：管理面业务 Controller 的受控资源写操作要齐备 `@SaCheckPermission`、`@Idempotent`、`@Log`；Controller 只做路由和编排，业务删除方法放 Service（不直调基类 `removeById`），查询返回 `Resp` 不裸返实体。**不是所有写接口都挂权限码**：登录/注册、个人中心（改自己的资料/密码）、内部接口（`X-Internal-Token`）、开放 API（scope 鉴权）、流式接口、页面级偏好（如看板，已有代码注释论证用 `@SaCheckLogin`）各按自己的认证模型；动手前读同类现有 Controller，别把“管理面规则”机械套到这些入口。
8. **Service 边界**：集合查询/返回用空集合不用 null；实体 `equals/hashCode` 只用主键，不带集合/关联/非表字段；远程调用显式超时并定义降级/重试；敏感词走 `@SensitiveWordFilter`，导入导出走 `ExcelUtils`；`@SaCheckPermission` 优先方法级，类级只在整类同权时用。
9. **配置与跨仓一致性**：配置类由启动类 `@EnableConfigurationProperties` 集中注册，不散落 `@Component`；改配置类后检查 yml 里的死键；新配置优先强类型 Properties。starter 版本遵循根 pom / CI 的 latest Release 校验，`deploy/install.sh` 的版本与 pom 一致；Nacos 共享配置不要写死密码，由 install.sh 用 `.env` 替换。菜单权限码、后端 `@SaCheckPermission`、前端 `v-auth`/action auth 三处必须一致（此三向检查未全自动）。
10. **实体/建表**：业务实体继承 `TenantBaseEntity`（有租户）或 `BaseEntity`；建表包含对应公共列。异步线程持久化的实体会丢 Sa-Token 上下文，不能继承带审计填充的基类，需自带字段并注释原因，建表同步去掉冗余审计列。纯关联表/只豁免的追加大表按既有例外做法。
11. **多入口登录收尾**：账号/手机/第三方入口共用统一收尾流程，避免各自 new `LoginUser` 漏填 `clientId/clientType/authType`。

## 审计模式

先跑架构门禁，再用上表之外的判断性规范人工审查。输出 `文件:行 → 规则/理由 → 整改建议`；没有违规就写空。不要重复报告门禁已经能抓的问题，也不要拿“某条铁律这么写”当理由去改已有设计有明确论证的入口（如看板、内部/认证端点）。

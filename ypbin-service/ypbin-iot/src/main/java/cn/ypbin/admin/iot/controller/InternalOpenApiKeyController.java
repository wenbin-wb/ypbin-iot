/*
 * Copyright (c) 2026-present ypbin-admin authors.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     https://www.apache.org/licenses/LICENSE-2.0
 */
package cn.ypbin.admin.iot.controller;

import cn.ypbin.admin.iot.openapi.OpenApiKeyService;
import cn.ypbin.admin.iot.openapi.OpenApiKeyVerifyDtos;
import cn.ypbin.starter.tenant.core.TenantContext;
import cn.ypbin.starter.core.model.R;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 开放 API Key **内部校验**端点（网关调用；受既有 /internal/** 的 X-Internal-Token 守护）。
 *
 * <p>失败统一 INVALID（防枚举）；成功返回虚拟主体 ID（保留段）+ scopes + 租户 —
 * 网关据此注入内部身份头（B2 已让 iot 权限解析认识虚拟主体）。</p>
 *
 * @author wenbin
 * @since 2026-10-01
 */
@RestController
@RequestMapping("/internal/open-api-key")
public class InternalOpenApiKeyController {

    private final OpenApiKeyService openApiKeyService;

    public InternalOpenApiKeyController(OpenApiKeyService openApiKeyService) {
        this.openApiKeyService = openApiKeyService;
    }

    @PostMapping("/verify")
    public R<OpenApiKeyVerifyDtos.VerifyResp> verify(
        @Valid @RequestBody OpenApiKeyVerifyDtos.VerifyReq req) {
        // 内部校验按 accessKeyId **跨租户全局定位**（Key 行归属租户由行本身携带）⇒ 显式忽略租户隔离
        return R.ok(TenantContext.executeIgnore(() -> openApiKeyService.verify(req)));
    }
}

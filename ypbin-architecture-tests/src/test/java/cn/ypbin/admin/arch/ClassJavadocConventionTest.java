/*
 * Copyright (c) 2026-present ypbin-admin authors.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     https://www.apache.org/licenses/LICENSE-2.0
 */
package cn.ypbin.admin.arch;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * 主源码的顶层类型必须有带 {@code @author wenbin} 与 {@code @since yyyy-MM-dd} 的类级 Javadoc。
 *
 * <p>这条约定原先只写在 skill 里，审计发现 17 个文件漏写且无人发现；现在由构建失败兜底，
 * skill 不再重复整段文字。只看顶层类型：嵌套类型与局部类不要求独立 Javadoc。</p>
 *
 * @author wenbin
 * @since 2026-12-18
 */
class ClassJavadocConventionTest {

    /** 顶层类型声明：顶格书写的 class/interface/enum/record（嵌套类型会缩进）。 */
    private static final Pattern TOP_LEVEL_TYPE = Pattern.compile(
        "^(?:public\\s+)?(?:final\\s+|abstract\\s+|sealed\\s+|non-sealed\\s+)?"
            + "(?:class|interface|enum|record)\\s+\\w+");

    private static final Pattern SINCE_DATE =
        Pattern.compile("@since\\s+\\d{4}-\\d{2}-\\d{2}");

    @Test
    @DisplayName("每个顶层类型都有 @author wenbin + @since yyyy-MM-dd")
    void topLevelTypesShouldHaveAuthorAndSince() throws IOException {
        List<String> violations = new ArrayList<>();
        for (Path source : SourceScan.mainSources()) {
            String content = Files.readString(source, StandardCharsets.UTF_8);
            List<String> lines = content.lines().toList();
            int typeLine = -1;
            for (int i = 0; i < lines.size(); i++) {
                if (TOP_LEVEL_TYPE.matcher(lines.get(i)).find()) {
                    typeLine = i;
                    break;
                }
            }
            if (typeLine < 0) {
                // package-info.java 等没有顶层类型；其他文件没有类型声明更可能是解析失明
                if (!source.getFileName().toString().equals("package-info.java")) {
                    violations.add(SourceScan.relative(source) + "：找不到顶层类型声明");
                }
                continue;
            }

            String prefix = String.join("\n", lines.subList(0, typeLine));
            int docEnd = prefix.lastIndexOf("*/");
            int docStart = docEnd < 0 ? -1 : prefix.lastIndexOf("/**", docEnd);
            if (docStart < 0
                || !onlyAnnotationsAndWhitespace(prefix.substring(docEnd + 2))) {
                violations.add(SourceScan.relative(source) + "：缺少类级 Javadoc");
                continue;
            }

            String doc = prefix.substring(docStart, docEnd + 2);
            if (!doc.contains("@author wenbin")) {
                violations.add(SourceScan.relative(source) + "：缺少 @author wenbin");
            }
            if (!SINCE_DATE.matcher(doc).find()) {
                violations.add(SourceScan.relative(source) + "：缺少 @since yyyy-MM-dd");
            }
        }

        assertThat(violations)
            .as("类级 Javadoc 约定由本测试强制；修复后 skill 只保留一句指针")
            .isEmpty();
    }

    @Test
    @DisplayName("每个主源码文件保留标准 Apache-2.0 license 头")
    void mainSourcesShouldKeepLicenseHeader() throws IOException {
        List<String> violations = new ArrayList<>();
        for (Path source : SourceScan.mainSources()) {
            String content = Files.readString(source, StandardCharsets.UTF_8);
            if (!content.startsWith("/*\n * Copyright (c) 2026-present ypbin-admin authors.")
                || !content.substring(0, Math.min(content.length(), 400))
                    .contains("Licensed under the Apache License, Version 2.0")) {
                violations.add(SourceScan.relative(source));
            }
        }

        assertThat(violations)
            .as("主源码必须保留与仓库一致的标准 license 头")
            .isEmpty();
    }

    @Test
    @DisplayName("规则自检：注解参数里的花括号不会让类级 Javadoc 被误判为缺失")
    void annotationArgumentsShouldNotHideJavadoc() {
        assertThat(onlyAnnotationsAndWhitespace(
            "\n@EnableConfigurationProperties({A.class, B.class})\n@MapperScan(\"x\")\n")).isTrue();
        assertThat(onlyAnnotationsAndWhitespace("\n;\n")).isFalse();
        assertThat(onlyAnnotationsAndWhitespace("\n@A(\"(\")\n")).isTrue();
    }

    /**
     * 判断 Javadoc 结束标记与类型声明之间是否只允许出现空白和注解（含嵌套括号与字符串）。
     */
    static boolean onlyAnnotationsAndWhitespace(String text) {
        int index = 0;
        while (index < text.length()) {
            char ch = text.charAt(index);
            if (Character.isWhitespace(ch)) {
                index++;
                continue;
            }
            if (ch != '@') {
                return false;
            }
            index++;
            while (index < text.length()
                && (Character.isJavaIdentifierPart(text.charAt(index)) || text.charAt(index) == '.')) {
                index++;
            }
            while (index < text.length() && Character.isWhitespace(text.charAt(index))) {
                index++;
            }
            if (index < text.length() && text.charAt(index) == '(') {
                int depth = 0;
                boolean inString = false;
                char quote = 0;
                while (index < text.length()) {
                    char c = text.charAt(index++);
                    if (inString) {
                        if (c == '\\') {
                            index++;
                        } else if (c == quote) {
                            inString = false;
                        }
                        continue;
                    }
                    if (c == '"' || c == '\'') {
                        inString = true;
                        quote = c;
                    } else if (c == '(') {
                        depth++;
                    } else if (c == ')' && --depth == 0) {
                        break;
                    }
                }
            }
        }
        return true;
    }
}

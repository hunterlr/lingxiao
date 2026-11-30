package com.lingxiao.modules.i18n.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.lingxiao.modules.i18n.entity.I18nMissingLog;
import org.apache.ibatis.annotations.Mapper;

/**
 * 缺失翻译记录 Mapper。
 *
 * <p>累加逻辑放在 {@code I18nMissingTracker}：先查后写，唯一键冲突时再查一次更新。
 * 不用 MySQL 的 {@code ON DUPLICATE KEY UPDATE}，PostgreSQL / 达梦同样可用。</p>
 */
@Mapper
public interface I18nMissingLogMapper extends BaseMapper<I18nMissingLog> {
}

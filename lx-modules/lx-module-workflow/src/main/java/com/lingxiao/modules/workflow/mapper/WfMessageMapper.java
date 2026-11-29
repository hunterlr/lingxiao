package com.lingxiao.modules.workflow.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.lingxiao.modules.workflow.entity.WfMessage;
import org.apache.ibatis.annotations.Mapper;

/**
 * 站内信 Mapper；读写都按当前登录人过滤。
 */
@Mapper
public interface WfMessageMapper extends BaseMapper<WfMessage> {
}
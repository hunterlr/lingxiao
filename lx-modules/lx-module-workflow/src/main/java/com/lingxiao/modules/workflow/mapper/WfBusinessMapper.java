package com.lingxiao.modules.workflow.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.lingxiao.modules.workflow.entity.WfBusiness;
import org.apache.ibatis.annotations.Mapper;

/**
 * 业务绑定 Mapper。
 */
@Mapper
public interface WfBusinessMapper extends BaseMapper<WfBusiness> {
}
package com.lingxiao.boot.workflow;

import com.lingxiao.modules.system.entity.SysDept;
import com.lingxiao.modules.system.entity.SysRole;
import com.lingxiao.modules.system.entity.SysUser;
import com.lingxiao.modules.system.mapper.SysDeptClosureMapper;
import com.lingxiao.modules.system.mapper.SysDeptMapper;
import com.lingxiao.modules.system.mapper.SysRoleMapper;
import com.lingxiao.modules.system.mapper.SysUserMapper;
import com.lingxiao.modules.system.mapper.SysUserRoleMapper;
import com.lingxiao.modules.workflow.dto.WorkflowUserVO;
import com.lingxiao.modules.workflow.spi.WorkflowIdentityProvider;
import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

/**
 * 工作流身份桥的实现（放在组合根）。
 *
 * <p>为什么不在 workflow 模块里做：那会让 workflow 依赖 system；也不在 system 里做：
 * 基座不该依赖可选的工作流模块。组合根两边都认识，正好合适。</p>
 *
 * <p>部门按整棵子树匹配，所以用户的候选组要包含自己部门的全部祖先：
 * 任务写 {@code dept:12} 时，12 及其下级部门的人都应该能看到。</p>
 */
@Component
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WorkflowIdentityBridge implements WorkflowIdentityProvider {

    private static final String ROLE_PREFIX = "role:";

    private static final String DEPT_PREFIX = "dept:";

    private final SysUserMapper userMapper;

    private final SysUserRoleMapper userRoleMapper;

    private final SysRoleMapper roleMapper;

    private final SysDeptMapper deptMapper;

    private final SysDeptClosureMapper deptClosureMapper;

    public WorkflowIdentityBridge(SysUserMapper userMapper, SysUserRoleMapper userRoleMapper,
                                  SysRoleMapper roleMapper, SysDeptMapper deptMapper,
                                  SysDeptClosureMapper deptClosureMapper) {
        this.userMapper = userMapper;
        this.userRoleMapper = userRoleMapper;
        this.roleMapper = roleMapper;
        this.deptMapper = deptMapper;
        this.deptClosureMapper = deptClosureMapper;
    }

    @Override
    public List<String> candidateGroupsOf(Long userId) {
        List<String> groups = new ArrayList<>();
        for (Long roleId : userRoleMapper.selectRoleIdsByUserId(userId)) {
            groups.add(ROLE_PREFIX + roleId);
        }
        SysUser user = userMapper.selectById(userId);
        if (user != null && user.getDeptId() != null) {
            deptClosureMapper.selectAncestors(user.getDeptId())
                    .forEach(closure -> groups.add(DEPT_PREFIX + closure.getAncestorId()));
        }
        return groups;
    }

    @Override
    public String describeGroup(String groupKey) {
        if (groupKey == null) {
            return "";
        }
        try {
            if (groupKey.startsWith(ROLE_PREFIX)) {
                Long roleId = Long.valueOf(groupKey.substring(ROLE_PREFIX.length()));
                SysRole role = roleMapper.selectById(roleId);
                return role == null ? groupKey : "角色「" + role.getRoleName() + "」";
            }
            if (groupKey.startsWith(DEPT_PREFIX)) {
                Long deptId = Long.valueOf(groupKey.substring(DEPT_PREFIX.length()));
                SysDept dept = deptMapper.selectById(deptId);
                return dept == null ? groupKey : "部门「" + dept.getDeptName() + "」";
            }
        } catch (NumberFormatException e) {
            return groupKey;
        }
        return groupKey;
    }

    @Override
    public String displayNameOf(Long userId) {
        SysUser user = userMapper.selectById(userId);
        if (user == null) {
            return null;
        }
        return user.getNickname() == null ? user.getUsername() : user.getNickname();
    }

    @Override
    public List<WorkflowUserVO> searchUsers(String keyword, int limit) {
        int size = Math.min(Math.max(limit, 1), 20);
        String text = keyword == null ? "" : keyword.trim();
        LambdaQueryWrapper<SysUser> wrapper = new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getStatus, "0")
                .eq(SysUser::getDelFlag, "0")
                .and(!text.isEmpty(), w -> w.like(SysUser::getUsername, text)
                        .or().like(SysUser::getNickname, text))
                .orderByAsc(SysUser::getUserId);
        List<SysUser> users = userMapper.selectPage(new Page<>(1, size), wrapper).getRecords();
        List<WorkflowUserVO> options = new ArrayList<>();
        for (SysUser user : users) {
            WorkflowUserVO vo = new WorkflowUserVO();
            vo.setUserId(String.valueOf(user.getUserId()));
            vo.setUsername(user.getUsername());
            vo.setNickname(user.getNickname());
            if (user.getDeptId() != null) {
                SysDept dept = deptMapper.selectById(user.getDeptId());
                if (dept != null) {
                    vo.setDeptName(dept.getDeptName());
                }
            }
            options.add(vo);
        }
        return options;
    }
}
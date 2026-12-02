package com.lingxiao.boot.workflow;

import com.lingxiao.modules.system.entity.SysDept;
import com.lingxiao.modules.system.entity.SysPost;
import com.lingxiao.modules.system.entity.SysRole;
import com.lingxiao.modules.system.entity.SysUser;
import com.lingxiao.modules.system.mapper.SysDeptClosureMapper;
import com.lingxiao.modules.system.mapper.SysDeptMapper;
import com.lingxiao.modules.system.mapper.SysPostMapper;
import com.lingxiao.modules.system.mapper.SysRoleMapper;
import com.lingxiao.modules.system.mapper.SysUserMapper;
import com.lingxiao.modules.system.mapper.SysUserPostMapper;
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
 * <p>组键约定：{@code role:} / {@code dept:} / {@code post:} / {@code deptLeader:}。</p>
 *
 * <p>部门按整棵子树匹配，所以用户的候选组要包含自己部门的全部祖先：
 * 任务写 {@code dept:12} 时，12 及其下级部门的人都应该能看到。</p>
 */
@Component
@ConditionalOnProperty(name = "lx.module.modules.workflow.enabled", havingValue = "true")
public class WorkflowIdentityBridge implements WorkflowIdentityProvider {

    private static final String ROLE_PREFIX = "role:";

    private static final String DEPT_PREFIX = "dept:";

    /** 岗位：用户拥有该岗位即可看到候选任务。 */
    private static final String POST_PREFIX = "post:";

    /** 部门负责人：部门 leader 字段与用户名 / 昵称匹配。 */
    private static final String DEPT_LEADER_PREFIX = "deptLeader:";

    private final SysUserMapper userMapper;

    private final SysUserRoleMapper userRoleMapper;

    private final SysRoleMapper roleMapper;

    private final SysDeptMapper deptMapper;

    private final SysDeptClosureMapper deptClosureMapper;

    private final SysUserPostMapper userPostMapper;

    private final SysPostMapper postMapper;

    public WorkflowIdentityBridge(SysUserMapper userMapper, SysUserRoleMapper userRoleMapper,
                                  SysRoleMapper roleMapper, SysDeptMapper deptMapper,
                                  SysDeptClosureMapper deptClosureMapper,
                                  SysUserPostMapper userPostMapper, SysPostMapper postMapper) {
        this.userMapper = userMapper;
        this.userRoleMapper = userRoleMapper;
        this.roleMapper = roleMapper;
        this.deptMapper = deptMapper;
        this.deptClosureMapper = deptClosureMapper;
        this.userPostMapper = userPostMapper;
        this.postMapper = postMapper;
    }

    @Override
    public List<String> candidateGroupsOf(Long userId) {
        List<String> groups = new ArrayList<>();
        for (Long roleId : userRoleMapper.selectRoleIdsByUserId(userId)) {
            groups.add(ROLE_PREFIX + roleId);
        }
        for (Long postId : userPostMapper.selectPostIdsByUserId(userId)) {
            groups.add(POST_PREFIX + postId);
        }
        SysUser user = userMapper.selectById(userId);
        if (user != null && user.getDeptId() != null) {
            deptClosureMapper.selectAncestors(user.getDeptId())
                    .forEach(closure -> groups.add(DEPT_PREFIX + closure.getAncestorId()));
        }
        if (user != null) {
            groups.addAll(deptLeaderGroups(user));
        }
        return groups;
    }

    /**
     * 部门负责人的候选组：用户名或昵称与 {@code sys_dept.leader} 相等的部门。
     *
     * <p>基座的 leader 是文本字段，这里做精确匹配（不做模糊）；
     * 名字重复时会多给几个部门，宁漏不差。</p>
     */
    private List<String> deptLeaderGroups(SysUser user) {
        List<String> names = new ArrayList<>();
        if (user.getUsername() != null && !user.getUsername().trim().isEmpty()) {
            names.add(user.getUsername().trim());
        }
        if (user.getNickname() != null && !user.getNickname().trim().isEmpty()
                && !names.contains(user.getNickname().trim())) {
            names.add(user.getNickname().trim());
        }
        if (names.isEmpty()) {
            return new ArrayList<>();
        }
        List<SysDept> depts = deptMapper.selectList(new LambdaQueryWrapper<SysDept>()
                .in(SysDept::getLeader, names)
                .eq(SysDept::getStatus, "0")
                .eq(SysDept::getDelFlag, "0"));
        List<String> groups = new ArrayList<>();
        for (SysDept dept : depts) {
            groups.add(DEPT_LEADER_PREFIX + dept.getDeptId());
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
            if (groupKey.startsWith(POST_PREFIX)) {
                Long postId = Long.valueOf(groupKey.substring(POST_PREFIX.length()));
                SysPost post = postMapper.selectById(postId);
                return post == null ? groupKey : "岗位「" + post.getPostName() + "」";
            }
            if (groupKey.startsWith(DEPT_LEADER_PREFIX)) {
                Long deptId = Long.valueOf(groupKey.substring(DEPT_LEADER_PREFIX.length()));
                SysDept dept = deptMapper.selectById(deptId);
                return dept == null ? groupKey : "部门负责人「" + dept.getDeptName() + "」";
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
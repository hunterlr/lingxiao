package com.lingxiao.boot.workflow;

import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.lingxiao.modules.system.entity.SysDept;
import com.lingxiao.modules.system.entity.SysPost;
import com.lingxiao.modules.system.entity.SysDeptClosure;
import com.lingxiao.modules.system.entity.SysRole;
import com.lingxiao.modules.system.entity.SysUser;
import com.lingxiao.modules.system.mapper.SysDeptClosureMapper;
import com.lingxiao.modules.system.mapper.SysDeptMapper;
import com.lingxiao.modules.system.mapper.SysPostMapper;
import com.lingxiao.modules.system.mapper.SysUserPostMapper;
import com.lingxiao.modules.system.mapper.SysRoleMapper;
import com.lingxiao.modules.system.mapper.SysUserMapper;
import com.lingxiao.modules.system.mapper.SysUserRoleMapper;
import com.lingxiao.modules.workflow.dto.WorkflowUserVO;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * 身份桥：候选组解析（角色 + 部门祖先）、组名与显示名。
 */
class WorkflowIdentityBridgeTest {

    private SysUserMapper userMapper;

    private SysUserRoleMapper userRoleMapper;

    private SysRoleMapper roleMapper;

    private SysDeptMapper deptMapper;

    private SysDeptClosureMapper deptClosureMapper;

    private SysUserPostMapper userPostMapper;

    private SysPostMapper postMapper;

    private WorkflowIdentityBridge bridge;

    @BeforeEach
    void setUp() {
        userMapper = mock(SysUserMapper.class);
        userRoleMapper = mock(SysUserRoleMapper.class);
        roleMapper = mock(SysRoleMapper.class);
        deptMapper = mock(SysDeptMapper.class);
        deptClosureMapper = mock(SysDeptClosureMapper.class);
        userPostMapper = mock(SysUserPostMapper.class);
        postMapper = mock(SysPostMapper.class);
        bridge = new WorkflowIdentityBridge(userMapper, userRoleMapper, roleMapper, deptMapper,
                deptClosureMapper, userPostMapper, postMapper);
    }

    private SysDeptClosure closure(long ancestorId, long descendantId) {
        SysDeptClosure closure = new SysDeptClosure();
        closure.setAncestorId(ancestorId);
        closure.setDescendantId(descendantId);
        return closure;
    }

    @Test
    void candidateGroupsContainRolesAndDeptAncestors() {
        when(userRoleMapper.selectRoleIdsByUserId(1L)).thenReturn(Arrays.asList(1L, 3L));
        SysUser user = new SysUser();
        user.setUserId(1L);
        user.setDeptId(12L);
        when(userMapper.selectById(1L)).thenReturn(user);
        when(deptClosureMapper.selectAncestors(12L))
                .thenReturn(Arrays.asList(closure(1L, 12L), closure(5L, 12L), closure(12L, 12L)));
        when(userPostMapper.selectPostIdsByUserId(1L)).thenReturn(Collections.singletonList(9L));
        user.setUsername("admin");
        user.setNickname("超级管理员");
        SysDept ledDept = new SysDept();
        ledDept.setDeptId(5L);
        when(deptMapper.selectList(any())).thenReturn(Collections.singletonList(ledDept));

        List<String> groups = bridge.candidateGroupsOf(1L);

        assertEquals(7, groups.size());
        assertTrue(groups.containsAll(Arrays.asList("role:1", "role:3", "dept:1", "dept:5", "dept:12",
                "post:9", "deptLeader:5")));
    }

    @Test
    void candidateGroupsEmptyWhenUserHasNoRoleAndNoDept() {
        when(userRoleMapper.selectRoleIdsByUserId(2L)).thenReturn(Collections.emptyList());
        when(userMapper.selectById(2L)).thenReturn(null);
        when(userPostMapper.selectPostIdsByUserId(2L)).thenReturn(Collections.emptyList());

        assertTrue(bridge.candidateGroupsOf(2L).isEmpty());
    }

    @Test
    void describeGroupResolvesRoleAndDept() {
        SysRole role = new SysRole();
        role.setRoleName("超级管理员");
        when(roleMapper.selectById(1L)).thenReturn(role);
        SysDept dept = new SysDept();
        dept.setDeptName("凌霄科技");
        when(deptMapper.selectById(5L)).thenReturn(dept);

        SysPost post = new SysPost();
        post.setPostName("总经理");
        when(postMapper.selectById(9L)).thenReturn(post);

        assertEquals("角色「超级管理员」", bridge.describeGroup("role:1"));
        assertEquals("部门「凌霄科技」", bridge.describeGroup("dept:5"));
        assertEquals("岗位「总经理」", bridge.describeGroup("post:9"));
        assertEquals("部门负责人「凌霄科技」", bridge.describeGroup("deptLeader:5"));
        assertEquals("unknown:1", bridge.describeGroup("unknown:1"));
        assertEquals("role:x", bridge.describeGroup("role:x"));
    }

    @Test
    void displayNameFallsBackToUsername() {
        SysUser user = new SysUser();
        user.setUsername("admin");
        when(userMapper.selectById(1L)).thenReturn(user);

        assertEquals("admin", bridge.displayNameOf(1L));
        assertEquals(null, bridge.displayNameOf(99L));
    }

    @Test
    void searchUsersReturnsLightweightOptions() {
        SysUser user = new SysUser();
        user.setUserId(1L);
        user.setUsername("admin");
        user.setNickname("管理员");
        user.setDeptId(5L);
        Page<SysUser> page = new Page<>(1, 20);
        page.setRecords(Collections.singletonList(user));
        when(userMapper.selectPage(any(), any())).thenReturn(page);
        SysDept dept = new SysDept();
        dept.setDeptName("凌霄科技");
        when(deptMapper.selectById(5L)).thenReturn(dept);

        List<WorkflowUserVO> options = bridge.searchUsers("adm", 20);

        assertEquals(1, options.size());
        assertEquals("1", options.get(0).getUserId());
        assertEquals("admin", options.get(0).getUsername());
        assertEquals("管理员", options.get(0).getNickname());
        assertEquals("凌霄科技", options.get(0).getDeptName());
    }
}
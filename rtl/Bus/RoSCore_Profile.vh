//SPDX-License-Identifier: LicenseRef-Rosnnel-Estudio-1.0
//Copyright (c) 2025-2026 Rosnnel Moncada
`ifndef ROSCORE_PROFILE_VH
`define ROSCORE_PROFILE_VH
// Window contract v1: 28 independent unsigned 64-bit counters. The committed
// START/STOP stores are excluded. Events and commands are staged together.
`define ROS_PROFILE_COUNT        28
`define ROS_PROFILE_VERSION      32'h5250_0001
`define ROS_PROFILE_BASE         32'h0001_0300
`define ROS_PROFILE_CYCLES       0
`define ROS_PROFILE_RETIRED0     1
`define ROS_PROFILE_RETIRED1     2
`define ROS_PROFILE_DUAL_RETIRE  3
`define ROS_PROFILE_SINGLE_RETIRE 4
`define ROS_PROFILE_ZERO_RETIRE  5
`define ROS_PROFILE_ISSUED0      6
`define ROS_PROFILE_ISSUED1      7
`define ROS_PROFILE_DUAL_ISSUE   8
`define ROS_PROFILE_RETIRED_MUL  9
`define ROS_PROFILE_RETIRED_DIV  10
`define ROS_PROFILE_M_BUSY       11
`define ROS_PROFILE_BLOCK_MEMORY 12
`define ROS_PROFILE_BLOCK_M      13
`define ROS_PROFILE_BLOCK_DEP    14
`define ROS_PROFILE_BLOCK_FETCH  15
`define ROS_PROFILE_BLOCK_OTHER  16
`define ROS_PROFILE_PAIR_CLASS   17
`define ROS_PROFILE_PAIR_RAW     18
`define ROS_PROFILE_PAIR_WAW     19
`define ROS_PROFILE_PAIR_OPERAND 20
`define ROS_PROFILE_PAIR_M       21
`define ROS_PROFILE_PAIR_OTHER   22
`define ROS_PROFILE_RAW_MEMORY   23
`define ROS_PROFILE_RAW_M        24
`define ROS_PROFILE_RAW_DEP      25
`define ROS_PROFILE_RAW_FETCH    26
`define ROS_PROFILE_RAW_OVERLAP  27
`endif

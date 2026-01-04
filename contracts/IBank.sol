// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

// IBank 接口
interface IBank {
    // 取款函数（接口标准化）
    function withdraw(uint256 _amount) external;
}
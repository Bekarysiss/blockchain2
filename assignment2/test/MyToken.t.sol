// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/MyToken.sol";

contract MyTokenTest is Test {
    MyToken token;
    address owner = address(this);
    address user1 = makeAddr("user1");
    address user2 = makeAddr("user2");

    function setUp() public {
        token = new MyToken();
        token.mint(user1, 100 ether);
        token.mint(user2, 50 ether);
    }

    // ==================== 12 UNIT TESTS ====================
    function test_Mint() public {
        token.mint(user1, 10 ether);
        assertEq(token.balanceOf(user1), 110 ether);
        assertEq(token.totalSupply(), 1160 ether); // 1000 initial + 100 + 50 + 10
    }

    function test_Transfer() public {
        vm.prank(user1);
        token.transfer(user2, 20 ether);
        assertEq(token.balanceOf(user1), 80 ether);
        assertEq(token.balanceOf(user2), 70 ether);
    }

    function test_Approve() public {
        vm.prank(user1);
        token.approve(user2, 30 ether);
        assertEq(token.allowance(user1, user2), 30 ether);
    }

    function test_TransferFrom() public {
        vm.prank(user1);
        token.approve(address(this), 40 ether);
        token.transferFrom(user1, user2, 40 ether);
        assertEq(token.balanceOf(user1), 60 ether);
        assertEq(token.balanceOf(user2), 90 ether);
    }

    function test_TransferZeroAmount() public {
        vm.prank(user1);
        token.transfer(user2, 0);
        assertEq(token.balanceOf(user1), 100 ether);
    }

    function test_Revert_TransferInsufficientBalance() public {
        vm.prank(user1);
        vm.expectRevert("ERC20: insufficient balance");
        token.transfer(user2, 200 ether);
    }

    function test_Revert_TransferFromInsufficientAllowance() public {
        vm.expectRevert("ERC20: insufficient allowance");
        token.transferFrom(user1, user2, 10 ether);
    }

    function test_Revert_TransferToZeroAddress() public {
        vm.prank(user1);
        vm.expectRevert(); // most ERC20 revert on zero address
        token.transfer(address(0), 10 ether);
    }

    function test_BalanceOf() public {
        assertEq(token.balanceOf(user1), 100 ether);
        assertEq(token.balanceOf(user2), 50 ether);
    }

    function test_TotalSupply() public {
        assertEq(token.totalSupply(), 1150 ether);
    }

    function test_ApproveZeroAmount() public {
        vm.prank(user1);
        token.approve(user2, 0);
        assertEq(token.allowance(user1, user2), 0);
    }

    function test_TransferFromAfterApprove() public {
        vm.prank(user1);
        token.approve(address(this), 25 ether);
        token.transferFrom(user1, user2, 25 ether);
        assertEq(token.allowance(user1, address(this)), 0);
    }

    // ==================== FUZZ TEST ====================
    function testFuzz_Transfer(uint256 amount, address to) public {
        vm.assume(to != address(0) && amount <= 100 ether && amount > 0);
        vm.prank(user1);
        uint256 before = token.balanceOf(user1);

        token.transfer(to, amount);

        assertEq(token.balanceOf(user1), before - amount);
        assertEq(token.balanceOf(to), token.balanceOf(to) + amount); // may have previous balance
        assertEq(token.totalSupply(), 1150 ether);
    }

    // ==================== INVARIANT TESTS ====================
    function invariant_TotalSupplyNeverChanges() public {
        assertEq(token.totalSupply(), 1150 ether);
    }

    function invariant_NoAddressExceedsTotalSupply() public {
        assertLe(token.balanceOf(user1), token.totalSupply());
        assertLe(token.balanceOf(user2), token.totalSupply());
        assertLe(token.balanceOf(address(this)), token.totalSupply());
    }
}
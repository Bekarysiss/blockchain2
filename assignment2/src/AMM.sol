// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./ERC20.sol";
import "./LPToken.sol";

contract AMM {
    ERC20 public immutable token0;
    ERC20 public immutable token1;
    LPToken public immutable lpToken;

    uint256 public reserve0;
    uint256 public reserve1;

    uint256 public constant FEE = 997;      // 0.3% fee
    uint256 public constant FEE_DENOM = 1000;

    event LiquidityAdded(address indexed provider, uint256 amount0, uint256 amount1, uint256 lpAmount);
    event LiquidityRemoved(address indexed provider, uint256 amount0, uint256 amount1, uint256 lpAmount);
    event Swap(address indexed user, address indexed tokenIn, uint256 amountIn, uint256 amountOut);

    constructor(address _token0, address _token1) {
        token0 = ERC20(_token0);
        token1 = ERC20(_token1);
        lpToken = new LPToken();
    }

    function addLiquidity(uint256 amount0Desired, uint256 amount1Desired, uint256 minLP)
        external returns (uint256 lpAmount)
    {
        uint256 totalSupply = lpToken.totalSupply();

        uint256 amount0;
        uint256 amount1;

        if (totalSupply == 0) {
            amount0 = amount0Desired;
            amount1 = amount1Desired;
            lpAmount = sqrt(amount0 * amount1);
        } else {
            uint256 amount0Optimal = (amount1Desired * reserve0) / reserve1;
            if (amount0Optimal <= amount0Desired) {
                amount0 = amount0Optimal;
                amount1 = amount1Desired;
            } else {
                amount0 = amount0Desired;
                amount1 = (amount0Desired * reserve1) / reserve0;
            }
            lpAmount = (amount0 * totalSupply) / reserve0;
        }

        require(lpAmount >= minLP, "Slippage: insufficient LP");

        token0.transferFrom(msg.sender, address(this), amount0);
        token1.transferFrom(msg.sender, address(this), amount1);

        if (totalSupply == 0) {
            reserve0 = amount0;
            reserve1 = amount1;
        } else {
            reserve0 += amount0;
            reserve1 += amount1;
        }

        lpToken.mint(msg.sender, lpAmount);
        emit LiquidityAdded(msg.sender, amount0, amount1, lpAmount);
    }

    function removeLiquidity(uint256 lpAmount, uint256 minAmount0, uint256 minAmount1)
        external returns (uint256 amount0, uint256 amount1)
    {
        uint256 totalSupply = lpToken.totalSupply();
        amount0 = (reserve0 * lpAmount) / totalSupply;
        amount1 = (reserve1 * lpAmount) / totalSupply;

        require(amount0 >= minAmount0 && amount1 >= minAmount1, "Slippage");

        lpToken.burn(msg.sender, lpAmount);

        reserve0 -= amount0;
        reserve1 -= amount1;

        token0.transfer(msg.sender, amount0);
        token1.transfer(msg.sender, amount1);

        emit LiquidityRemoved(msg.sender, amount0, amount1, lpAmount);
    }

    function getAmountOut(address tokenIn, uint256 amountIn) public view returns (uint256) {
        bool isToken0 = tokenIn == address(token0);
        uint256 reserveIn = isToken0 ? reserve0 : reserve1;
        uint256 reserveOut = isToken0 ? reserve1 : reserve0;

        uint256 amountInWithFee = amountIn * FEE / FEE_DENOM;
        return (reserveOut * amountInWithFee) / (reserveIn + amountInWithFee);
    }

    function swap(address tokenIn, uint256 amountIn, uint256 minAmountOut)
        external returns (uint256 amountOut)
    {
        bool isToken0 = tokenIn == address(token0);
        ERC20 inToken = isToken0 ? token0 : token1;
        ERC20 outToken = isToken0 ? token1 : token0;

        uint256 reserveIn = isToken0 ? reserve0 : reserve1;
        uint256 reserveOut = isToken0 ? reserve1 : reserve0;

        inToken.transferFrom(msg.sender, address(this), amountIn);

        uint256 amountInWithFee = amountIn * FEE / FEE_DENOM;
        amountOut = (reserveOut * amountInWithFee) / (reserveIn + amountInWithFee);

        require(amountOut >= minAmountOut, "Slippage: output too low");

        outToken.transfer(msg.sender, amountOut);

        if (isToken0) {
            reserve0 += amountIn;
            reserve1 -= amountOut;
        } else {
            reserve1 += amountIn;
            reserve0 -= amountOut;
        }

        emit Swap(msg.sender, tokenIn, amountIn, amountOut);
    }

    function sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }
}
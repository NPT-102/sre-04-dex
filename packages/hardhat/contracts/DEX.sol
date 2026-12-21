// SPDX-License-Identifier: MIT
pragma solidity 0.8.20; //Do not change the solidity version as it negatively impacts submission grading
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
contract DEX {
    IERC20 public immutable token;
    constructor(address tokenAddr) {
        token = IERC20(tokenAddr);
    }

    uint256 public totalLiquidity;
    mapping(address => uint256) public liquidity;
    error DexAlreadyInitialized();
    error InvalidEthAmount();
    error InvalidTokenAmount();
    error InsufficientLiquidity();
    event EthToTokenSwap(address indexed swapper, uint256 tokenOutput, uint256 ethInput);
    event TokenToEthSwap(address indexed swapper, uint256 tokensInput, uint256 ethOutput);
    event LiquidityProvided(address indexed liquidityProvider, uint256 liquidityMinted, uint256 ethInput, uint256 tokensInput);
    event LiquidityRemoved(address indexed liquidityRemover, uint256 liquidityWithdrawn, uint256 ethOutput, uint256 tokensOutput);

    function init(uint256 tokens) public payable returns (uint256) {
        if (totalLiquidity != 0) revert DexAlreadyInitialized();
        if (tokens == 0) revert InvalidTokenAmount();
        if (msg.value == 0) revert InvalidEthAmount();
        totalLiquidity = msg.value;
        liquidity[msg.sender] = msg.value;
        require(token.transferFrom(msg.sender, address(this), tokens));
        return msg.value;
    }
    function price(uint256 xInput, uint256 xReserves, uint256 yReserves) public pure returns (uint256) {
        uint256 a = xInput * 997;
        return a * yReserves / (1000 * xReserves + a);
    }
    function getLiquidity(address lp) public view returns (uint256) {
        return liquidity[lp];
    }
    function ethToToken() public payable returns (uint256 output) {
        if (msg.value == 0) revert InvalidEthAmount();
        require(totalLiquidity > 0);
        output = price(msg.value, address(this).balance - msg.value, token.balanceOf(address(this)));
        require(token.transfer(msg.sender, output));
        emit EthToTokenSwap(msg.sender, output, msg.value);
    }
    function _pay(uint256 amount) private {
        (bool ok,) = payable(msg.sender).call{value: amount}("");
        require(ok);
    }
    function tokenToEth(uint256 tokenInput) public returns (uint256 output) {
        if (tokenInput == 0) revert InvalidTokenAmount();
        require(totalLiquidity > 0);
        output = price(tokenInput, token.balanceOf(address(this)), address(this).balance);
        require(token.transferFrom(msg.sender, address(this), tokenInput));
        _pay(output);
        emit TokenToEthSwap(msg.sender, tokenInput, output);
    }
    function deposit() public payable returns (uint256 tokensDeposited) {
        if (msg.value == 0) revert InvalidEthAmount();
        uint256 reserve = address(this).balance - msg.value;
        uint256 shares = msg.value * totalLiquidity / reserve;
        require(shares > 0);
        tokensDeposited = msg.value * token.balanceOf(address(this)) / reserve + 1;
        liquidity[msg.sender] += shares;
        totalLiquidity += shares;
        require(token.transferFrom(msg.sender, address(this), tokensDeposited));
        emit LiquidityProvided(msg.sender, shares, msg.value, tokensDeposited);
    }
    function withdraw(uint256 amount) public returns (uint256 ethAmount, uint256 tokenAmount) {
        if (amount == 0 || amount > liquidity[msg.sender]) revert InsufficientLiquidity();
        ethAmount = amount * address(this).balance / totalLiquidity;
        tokenAmount = amount * token.balanceOf(address(this)) / totalLiquidity;
        liquidity[msg.sender] -= amount;
        totalLiquidity -= amount;
        require(token.transfer(msg.sender, tokenAmount));
        _pay(ethAmount);
        emit LiquidityRemoved(msg.sender, amount, ethAmount, tokenAmount);
    }
}

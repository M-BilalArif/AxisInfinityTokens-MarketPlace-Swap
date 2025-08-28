// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IZeussICO {
    function getCurrentPrice() external view returns (uint256);
}

contract ZForge_Swap is Ownable, ReentrancyGuard {
    IERC20 public ZFTAddress;
    IERC20 public ZFXAddress;
    IERC20 public ZFGAddress;
    IERC20 public USDTAddress;
    IZeussICO public zeussICO;

    // Token prices in wei (considering 18 decimals)
    uint256 public ZFTPrice;
    uint256 public ZFXPrice;
    // Fee percentage (e.g., 5 means 5%)
    uint256 public feePercent = 5;

    enum TokenType {
        ZFT,
        ZFX,
        ZFG
    }

    constructor(
        address _ZFTAddress,
        address _ZFXAddress,
        address _ZFGAddress,
        address _USDTAddress,
        address _zeussICOAddress,
        uint256 _ZFTPrice,
        uint256 _ZFXPrice
     ) Ownable(msg.sender) {
        ZFTAddress = IERC20(_ZFTAddress);
        ZFXAddress = IERC20(_ZFXAddress);
        ZFGAddress = IERC20(_ZFGAddress);
        USDTAddress = IERC20(_USDTAddress);
        zeussICO = IZeussICO(_zeussICOAddress);

        ZFTPrice = _ZFTPrice;
        ZFXPrice = _ZFXPrice;
     }
    
     function ZFGPrice ()public view returns (uint256 _ZFGPrice){
     return zeussICO.getCurrentPrice();

     }

    // Function to get current token prices
    function tokenPrices()
        external
        view
        returns (
            uint256 _ZFTPrice,
            uint256 _ZFXPrice,
            uint256 _ZFGPrice
        )
    {
        return (ZFTPrice, ZFXPrice, ZFGPrice());
    }

    // Functions to update token prices
    function updateZFTPrice(uint256 _price) external onlyOwner {
        ZFTPrice = _price;
    }

    function updateZFXPrice(uint256 _price) external onlyOwner {
        ZFXPrice = _price;
    }


    // Function to update fee percentage
    function updateFeePercent(uint256 _feePercent) external onlyOwner {
        require(_feePercent <= 100, "Fee cannot exceed 100%");
        feePercent = _feePercent;
    }

    // --- Swap tokens with fee deduction ---
    function swapTokens(
        TokenType fromToken,
        TokenType toToken,
        uint256 _amount
    ) external nonReentrant{
        require(_amount > 0, "Amount must be greater than zero");
        require(fromToken != toToken, "Cannot swap same token");

        IERC20 fromIERC20;
        IERC20 toIERC20;

        if (fromToken == TokenType.ZFT) {
            fromIERC20 = ZFTAddress;
        } else if (fromToken == TokenType.ZFX) {
            fromIERC20 = ZFXAddress;
        } else {
            fromIERC20 = ZFGAddress;
        }

        if (toToken == TokenType.ZFT) {
            toIERC20 = ZFTAddress;
        } else if (toToken == TokenType.ZFX) {
            toIERC20 = ZFXAddress;
        } else {
            toIERC20 = ZFGAddress;
        }

        // Transfer 'from' tokens from user to contract
        require(fromIERC20.transferFrom(msg.sender, address(this), _amount), "TransferFrom failed");
         
       // Calculate amount in USD terms
        uint256 amountInUSD = (_amount * getTokenPrice(fromToken)) / (10**18);
        uint256 toAmount = (amountInUSD * (10**18)) / getTokenPrice(toToken);
        
        // Deduct fee
        uint256 feeAmount = (toAmount * feePercent) / 100;
        uint256 finalAmount = toAmount - feeAmount;

        // Transfer the token to the user
        require(toIERC20.transfer(msg.sender, finalAmount), "Transfer to user failed");
        // Transfer fee to owner
        require(toIERC20.transfer(owner(), feeAmount), "Transfer fee failed");
    }

    // Add this function inside your contract

    function calculateTokenAmount(
        TokenType fromToken,
        TokenType toToken,
        uint256 _amount
    ) public view returns (uint256) {
        require(_amount > 0, "Amount must be greater than zero");
        require(fromToken != toToken, "Tokens must be different");

        // Calculate the equivalent amount in the target token
        uint256 amountInUSD = (_amount * getTokenPrice(fromToken)) / (10**18);
        uint256 toTokenAmount = (amountInUSD * (10**18)) /
            getTokenPrice(toToken);

        // Deduct fee
        uint256 feeAmount = (toTokenAmount * feePercent) / 100;
        uint256 finalAmount = toTokenAmount - feeAmount;

        return finalAmount;
    }



    // Swap ZFG to USDT (Stablecoin)
    function swapZFGToUSDT(uint256 _amount) external nonReentrant{
        require(_amount > 0, "Amount must be greater than zero");
        require(ZFGAddress.transferFrom(msg.sender, address(this), _amount), "TransferFrom failed");

        uint256 usdtAmount = (_amount * calculateZFGToUSDTAmount(_amount))  ;
        uint256 feeUSDT = (usdtAmount * feePercent) / 100;
        uint256 finalUSDT = usdtAmount - feeUSDT;

        require(USDTAddress.transfer(msg.sender, finalUSDT), "Transfer to user failed");
        require(USDTAddress.transfer(owner(), feeUSDT), "Transfer fee failed");
    }
    
    function calculateZFGToUSDTAmount(
        uint256 _ZFGamount
    ) public view returns (uint256) {
        require(_ZFGamount > 0, "Amount must be greater than zero");
        // Calculate the equivalent amount in the target token
        uint256 amountInUSD =  (_ZFGamount * ZFGPrice()) / (10**18);
         
        // Deduct fee
        uint256 feeAmount = (amountInUSD * feePercent) / 100;
        uint256 finalAmount = amountInUSD - feeAmount;

        return finalAmount;
    }


    // Function to calculate tokens after deducting fee
    function calculateTokensAfterFee(TokenType token, uint256 _amount)
        external
        view
        returns (uint256)
    {
        uint256 tokenAmount = 0;
        if (token == TokenType.ZFT) {
            tokenAmount = _amount;
        } else if (token == TokenType.ZFX) {
            tokenAmount = _amount;
        } else if (token == TokenType.ZFG) {
            tokenAmount = _amount;
        }
        uint256 feeAmount = (tokenAmount * feePercent) / 100;
        return tokenAmount - feeAmount;
    }

    // Internal function to get token price
    function getTokenPrice(TokenType token) internal view returns (uint256) {
        if (token == TokenType.ZFT) {
            return ZFTPrice;
        } else if (token == TokenType.ZFX) {
            return ZFXPrice;
        } else {
            uint256 price=ZFGPrice();
            price=price*1e12;
            return price;
        }
    }

    // Owner functions to update addresses
    function updateZFTAddress(address _ZFTAddress) external nonReentrant onlyOwner {
        ZFTAddress = IERC20(_ZFTAddress);
    }

    function updateZFXAddress(address _ZFXAddress) external nonReentrant onlyOwner {
        ZFXAddress = IERC20(_ZFXAddress);
    }

    function updateZFGAddress(address _ZFGAddress) external onlyOwner {
        ZFGAddress = IERC20(_ZFGAddress);
    }

    function updateUSDTAddress(address _USDTAddress) external onlyOwner {
        USDTAddress = IERC20(_USDTAddress);
    }

    // Owner withdraw functions
    function withdrawToken(address _tokenAddress) external nonReentrant onlyOwner {
        IERC20 token = IERC20(_tokenAddress);
        uint256 balance = token.balanceOf(address(this));
        require(token.transfer(owner(), balance), "Withdraw transfer failed");
    }

    function withdrawETH() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }
}

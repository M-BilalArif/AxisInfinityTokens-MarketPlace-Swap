// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;


import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract ZForgeX_Token is ERC20, Ownable,ReentrancyGuard { 
    uint256 public  constant maxSupply  = 500000000*1e18;
    constructor() ERC20("ZForgeX", "ZFX") Ownable(msg.sender) {  
    }

    function mint(address to, uint256 amount) public onlyOwner {
        require (amount+totalSupply() <= maxSupply, "Max Supply reached");
        _mint(to, amount);
    }

    function transferFromContract(address _to,uint256 amount) external onlyOwner nonReentrant {
        require(amount > 0 , "Amount must be greater than 0");
        _transfer(address(this),_to,amount);
    }

    function burn( uint256 amount) public   {
        _burn(msg.sender, amount);
    }
}

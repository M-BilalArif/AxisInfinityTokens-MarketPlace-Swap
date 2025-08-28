
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/Pausable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol"; // For IERC721 interface
import "./NFT.sol"; // Assuming MyNFT.sol is in the same directory; adjust if needed

contract GameRewardDistribution is AccessControl, Ownable, Pausable, ReentrancyGuard {
    bytes32 public constant GAME_ADMIN_ROLE = keccak256("GAME_ADMIN_ROLE");

    IERC20 public zftToken;
    IERC20 public zfxToken;
    ZFTNFT public nftContract;

    uint256 public claimWindow = 24 hours; // Time window to claim after achieving a level
    uint256 public minClaimInterval = 24 hours; // Minimum time between claims

    struct LevelReward {
        uint256 zftAmount;
        uint256 zfxAmount;
        uint256 nftCount; // Number of NFTs to award for this level
    }

    mapping(uint256 => LevelReward) public levelRewards; // Level => reward details
    mapping(address => uint256) public playerCurrentLevels; // Player => current level
    mapping(address => uint256) public playerLastClaimTimes; // Player => last claim timestamp
    mapping(address => mapping(uint256 => uint256)) public playerAchievementTimes; // Player => level => achievement timestamp
    mapping(address => mapping(uint256 => bool)) public playerClaimedLevels; // Player => level => claimed

    // Events for tracking
    event LevelRewardSet(uint256 indexed level, uint256 zftAmount, uint256 zfxAmount, uint256 nftCount);
    event PlayerLevelSet(address indexed player, uint256 newLevel);
    event RewardsClaimed(address indexed player, uint256 zftAmount, uint256 zfxAmount, uint256 nftCount, uint256[] nftIds);
    event ClaimWindowUpdated(uint256 newWindow);
    event MinClaimIntervalUpdated(uint256 newInterval);

    constructor(
        address _zftAddress,
        address _zfxAddress,
        address _nftAddress,
        address initialOwner
    ) Ownable(initialOwner) {
        zftToken = IERC20(_zftAddress);
        zfxToken = IERC20(_zfxAddress);
        nftContract = ZFTNFT(_nftAddress);

        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
        _grantRole(GAME_ADMIN_ROLE, initialOwner);
    }

    // Owner sets rewards for a specific level
    function setLevelReward(
        uint256 level,
        uint256 zftAmount,
        uint256 zfxAmount,
        uint256 nftCount
    ) external onlyOwner {
        require(level > 0, "Invalid level");
        levelRewards[level] = LevelReward(zftAmount, zfxAmount, nftCount);
        emit LevelRewardSet(level, zftAmount, zfxAmount, nftCount);
    }

    // Game admin sets a player's level (incremental)
    function setPlayerLevel(address player, uint256 newLevel) external onlyRole(GAME_ADMIN_ROLE) whenNotPaused {
        require(newLevel > playerCurrentLevels[player], "Level must increase");
        for (uint256 i = playerCurrentLevels[player] + 1; i <= newLevel; i++) {
            if (playerAchievementTimes[player][i] == 0) {
                playerAchievementTimes[player][i] = block.timestamp;
            }
        }
        playerCurrentLevels[player] = newLevel;
        emit PlayerLevelSet(player, newLevel);
    }

    // Player claims all eligible rewards
    function claimRewards() external nonReentrant whenNotPaused {
        address player = msg.sender;
        require(block.timestamp >= playerLastClaimTimes[player] + minClaimInterval, "Claim too soon");

        uint256 totalZFT = 0;
        uint256 totalZFX = 0;
        uint256 totalNFTs = 0;

        // Calculate total rewards across unclaimed levels
        uint256 currentLevel = playerCurrentLevels[player];
        for (uint256 i = 1; i <= currentLevel; i++) {
            if (!playerClaimedLevels[player][i] &&
                playerAchievementTimes[player][i] > 0 &&
                block.timestamp <= playerAchievementTimes[player][i] + claimWindow) {
                LevelReward memory reward = levelRewards[i];
                totalZFT += reward.zftAmount;
                totalZFX += reward.zfxAmount;
                totalNFTs += reward.nftCount;
                playerClaimedLevels[player][i] = true;
            }
        }

        require(totalZFT > 0 || totalZFX > 0 || totalNFTs > 0, "No rewards to claim");

        // Transfer ERC20 tokens
        if (totalZFT > 0) {
            require(zftToken.balanceOf(address(this)) >= totalZFT, "Insufficient ZFT balance");
            zftToken.transfer(player, totalZFT);
        }
        if (totalZFX > 0) {
            require(zfxToken.balanceOf(address(this)) >= totalZFX, "Insufficient ZFX balance");
            zfxToken.transfer(player, totalZFX);
        }

        // Transfer NFTs
        uint256[] memory nftIds = new uint256[](totalNFTs);
        if (totalNFTs > 0) {
            uint256 collectedNFTs = 0;
            // Use tokenOfOwnerByIndex to iterate through contract's NFT balance
            uint256 balance = nftContract.balanceOf(address(this));
            require(balance >= totalNFTs, "Insufficient NFTs in contract");
            for (uint256 i = 0; i < balance && collectedNFTs < totalNFTs; i++) {
                uint256 tokenId = nftContract.tokenOfOwnerByIndex(address(this), i);
                nftIds[collectedNFTs] = tokenId;
                collectedNFTs++;
            }
            // Transfer collected NFTs
            for (uint256 i = 0; i < collectedNFTs; i++) {
                nftContract.transferFrom(address(this), player, nftIds[i]);
            }
        }

        playerLastClaimTimes[player] = block.timestamp;
        emit RewardsClaimed(player, totalZFT, totalZFX, totalNFTs, nftIds);
    }

    // Emergency withdraw for any ERC20 (in case of mistakes)
    function emergencyWithdrawERC20(IERC20 token) external onlyOwner {
        token.transfer(msg.sender, token.balanceOf(address(this)));
    }

    // Emergency withdraw for NFTs (in case of mistakes)
    function emergencyWithdrawNFTs(uint256[] calldata tokenIds) external onlyOwner {
        for (uint256 i = 0; i < tokenIds.length; i++) {
            nftContract.transferFrom(address(this), msg.sender, tokenIds[i]);
        }
    }

    // Update claim window
    function updateClaimWindow(uint256 newWindow) external onlyOwner {
        claimWindow = newWindow;
        emit ClaimWindowUpdated(newWindow);
    }

    // Update min claim interval
    function updateMinClaimInterval(uint256 newInterval) external onlyOwner {
        minClaimInterval = newInterval;
        emit MinClaimIntervalUpdated(newInterval);
    }

    // Pause the contract (only owner)
    function pause() external onlyOwner {
        _pause();
    }

    // Unpause the contract (only owner)
    function unpause() external onlyOwner {
        _unpause();
    }

    // View function to calculate pending rewards for a player (without claiming)
    function getPendingRewards(address player) external view returns (uint256 pendingZFT, uint256 pendingZFX, uint256 pendingNFTs) {
        uint256 currentLevel = playerCurrentLevels[player];
        for (uint256 i = 1; i <= currentLevel; i++) {
            if (!playerClaimedLevels[player][i] &&
                playerAchievementTimes[player][i] > 0 &&
                block.timestamp <= playerAchievementTimes[player][i] + claimWindow) {
                LevelReward memory reward = levelRewards[i];
                pendingZFT += reward.zftAmount;
                pendingZFX += reward.zfxAmount;
                pendingNFTs += reward.nftCount;
            }
        }
    }

    // View available NFTs count
    function getAvailableNFTCount() external view returns (uint256) {
        return nftContract.balanceOf(address(this));
    }
}

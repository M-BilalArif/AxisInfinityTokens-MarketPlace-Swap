//LIKES
//TOTAL LISTED 
// BID CREATE OFFER



// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "./NFT.sol";  // Assuming this is your ZFTNFT contract; adjust if needed

// Marketplace Contract
contract ZFTNFT_MarketPlace is Ownable, ReentrancyGuard {
    ZFTNFT public nftContract;

    // Supported currencies
    IERC20 public zfxToken;
    IERC20 public zftToken;
    IERC20 public zfgToken;
    // ETH is native, no IERC20 needed

    uint256 public constant FEE_PERCENT = 5; // 5% fee

    enum Currency {
        ETH,
        ZFX,
        ZFT,
        ZFG
    }

    struct Listing {
        address seller;
        uint256 price; // Price with 18 decimals
        Currency currency;
        bool active;
    }

    mapping(uint256 => Listing) public listings;

    // Events for tracking activities
    event NFTListed(
        uint256 indexed tokenId,
        address indexed seller,
        uint256 price,
        Currency currency
    );
    event NFTSold(
        uint256 indexed tokenId,
        address indexed buyer,
        address indexed seller,
        uint256 price,
        Currency currency,
        uint256 fee,
        uint256 sellerAmount
    );
    event ListingCancelled(uint256 indexed tokenId, address indexed seller);

    constructor(
        address _nftAddress,
        address _zfxAddress,
        address _zftAddress,
        address _zfgAddress,
        address initialOwner
    ) Ownable(initialOwner) {
        nftContract = ZFTNFT(_nftAddress);
        zfxToken = IERC20(_zfxAddress);
        zftToken = IERC20(_zftAddress);
        zfgToken = IERC20(_zfgAddress);
    }

    // Seller lists NFT: Must approve marketplace first
    function listNFT(
        uint256 tokenId,
        uint256 price,
        Currency currency
    ) external nonReentrant {
        require(nftContract.ownerOf(tokenId) == msg.sender, "Not the owner");
        require(price > 0, "Price must be positive");
        require(!listings[tokenId].active, "Already listed");

        // Transfer NFT to marketplace escrow
        nftContract.transferFrom(msg.sender, address(this), tokenId);

        listings[tokenId] = Listing({
            seller: msg.sender,
            price: price,
            currency: currency,
            active: true
        });

        emit NFTListed(tokenId, msg.sender, price, currency);
    }

    // Buyer purchases NFT (Fixed for reentrancy and transfer checks)
    function buyNFT(uint256 tokenId) external payable nonReentrant {
        Listing memory listing = listings[tokenId];
        require(listing.active, "Not listed");

        uint256 fee = (listing.price * FEE_PERCENT) / 100;
        uint256 sellerAmount = listing.price - fee;

        // Effects: Update state first (deactivate listing) to prevent reentrancy
        listings[tokenId].active = false;

        // Handle payment based on currency (Interactions: External calls after state update)
        if (listing.currency == Currency.ETH) {
            require(msg.value == listing.price, "Incorrect ETH amount");
            // Send fee to owner
            payable(owner()).transfer(fee);
            // Send to seller
            payable(listing.seller).transfer(sellerAmount);
        } else {
            require(msg.value == 0, "No ETH needed for ERC20 payment");
            IERC20 token;
            if (listing.currency == Currency.ZFX) {
                token = zfxToken;
            } else if (listing.currency == Currency.ZFT) {
                token = zftToken;
            } else if (listing.currency == Currency.ZFG) {
                token = zfgToken;
            }
            // Buyer must approve marketplace first for ERC20
            require(
                token.transferFrom(msg.sender, address(this), listing.price),
                "Buyer transferFrom failed"
            );
            // Send fee to owner
            require(token.transfer(owner(), fee), "Fee transfer failed");
            // Send to seller
            require(
                token.transfer(listing.seller, sellerAmount),
                "Seller transfer failed"
            );
        }

        // Final Interaction: Transfer NFT to buyer (after all state and payments)
        nftContract.transferFrom(address(this), msg.sender, tokenId);

        emit NFTSold(
            tokenId,
            msg.sender,
            listing.seller,
            listing.price,
            listing.currency,
            fee,
            sellerAmount
        );
    }

    // Seller can cancel listing
    function cancelListing(uint256 tokenId) external nonReentrant {
        Listing memory listing = listings[tokenId];
        require(listing.active, "Not listed");
        require(listing.seller == msg.sender, "Not the seller");

        // Return NFT to seller
        nftContract.transferFrom(address(this), msg.sender, tokenId);

        listings[tokenId].active = false;

        emit ListingCancelled(tokenId, msg.sender);
    }

    // Additional important features: Withdraw any stuck funds (for owner)
    function withdrawETH() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }

    function withdrawERC20(IERC20 token) external onlyOwner {
        token.transfer(owner(), token.balanceOf(address(this)));
    }
}

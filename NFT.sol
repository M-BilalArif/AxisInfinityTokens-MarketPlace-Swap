// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";


// NFT Contract: ERC721 with owner minting, enumerable for listing owned tokens (ERC20-like feature for enumeration)
contract  ZFTNFT is ERC721, ERC721Enumerable, Ownable {
    uint256 private _nextTokenId;

    // Events for tracking activities
    event NFTMinted(address indexed owner, uint256 indexed tokenId);

    constructor(address initialOwner) ERC721(" ZFTNFT", " ZFTNFT") Ownable(initialOwner) {}

    function mint() external onlyOwner returns (uint256) {
        uint256 tokenId = _nextTokenId++;
        _safeMint(owner(), tokenId);
        emit NFTMinted(owner(), tokenId);
        return tokenId;
    }

    // The following functions are overrides required by Solidity for ERC721Enumerable
    function _update(address to, uint256 tokenId, address auth)
        internal
        override(ERC721, ERC721Enumerable)
        returns (address)
    {
        return super._update(to, tokenId, auth);
    }

    function _increaseBalance(address account, uint128 value)
        internal
        override(ERC721, ERC721Enumerable)
    {
        super._increaseBalance(account, value);
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721, ERC721Enumerable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }

    // Additional ERC20-like features: totalSupply (from Enumerable)
    // Note: ERC721 doesn't have decimals, but since it's NFT, not applicable.
}
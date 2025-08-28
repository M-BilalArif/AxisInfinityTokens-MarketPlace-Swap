//URI 
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

// NFT Contract: ERC721 with owner minting, enumerable for listing owned tokens (ERC20-like feature for enumeration)
contract ZFTNFT is ERC721, ERC721Enumerable, Ownable {
    uint256 private _nextTokenId;

    // Per-NFT name and description
    mapping(uint256 => string) public nftNames;
    mapping(uint256 => string) public nftDescriptions;

    // Events for tracking activities
    event NFTMinted(address indexed owner, uint256 indexed tokenId, string name, string description);
    event NFTBatchMinted(address indexed owner, uint256 startTokenId, uint256 amount);

    constructor(address initialOwner) ERC721("ZForgeNFT", "ZFTNFT") Ownable(initialOwner) {}

    // Mint a single NFT with name and description
    function mint(address _owner, string memory name, string memory description) external onlyOwner returns (uint256) {
        uint256 tokenId = _nextTokenId++;
        _safeMint(_owner, tokenId);
        nftNames[tokenId] = name;
        nftDescriptions[tokenId] = description;
        tokenURI(tokenId);
        emit NFTMinted(_owner, tokenId, name, description);
        return tokenId;
    }

    // Bulk mint multiple NFTs with names and descriptions
    function mintBatch(
        address _owner,
        uint256 amount,
        string[] memory names,
        string[] memory descriptions
    ) external onlyOwner returns (uint256 startTokenId) {
        require(amount > 0, "Amount must be greater than zero");
        require(names.length == amount, "Names length must match amount");
        require(descriptions.length == amount, "Descriptions length must match amount");

        startTokenId = _nextTokenId;
        for (uint256 i = 0; i < amount; i++) {
            uint256 tokenId = _nextTokenId++;
            _safeMint(_owner, tokenId);
            nftNames[tokenId] = names[i];
            nftDescriptions[tokenId] = descriptions[i];
            emit NFTMinted(_owner, tokenId, names[i], descriptions[i]);
        }
        emit NFTBatchMinted(_owner, startTokenId, amount);
        return startTokenId;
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
}

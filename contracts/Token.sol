// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.0.0
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract MemeFunToken is ERC20, Ownable {
    constructor(address minterTo,string memory name, string memory  symbol)
        ERC20(name, symbol)
        Ownable()
    {
         _mint(minterTo, 1_000_000_000);
    }
}

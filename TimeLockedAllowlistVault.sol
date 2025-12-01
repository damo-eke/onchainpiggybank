// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Time-Locked Allowlisted Piggy Bank
/// @notice Allowlisted addresses can deposit ETH and withdraw their own funds after a global unlock time.
contract TimeLockedAllowlistVault {
    // --- State ---

    /// @notice Owner / admin of the contract
    address public owner;

    /// @notice Timestamp (in seconds) after which withdrawals are allowed
    uint256 public unlockTime;

    /// @notice Tracks whether an address is allowed to interact (deposit/withdraw)
    mapping(address => bool) public isAllowlisted;

    /// @notice Per-address deposited balance
    mapping(address => uint256) public balances;

    // --- Events ---

    event AllowlistUpdated(address indexed user, bool isAllowed);
    event Deposited(address indexed from, uint256 amount);
    event Withdrawn(address indexed to, uint256 amount);

    // --- Modifiers ---

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    modifier onlyAllowlisted() {
        require(isAllowlisted[msg.sender], "Not allowlisted");
        _;
    }

    // --- Constructor ---

    /// @param _unlockTime Unix timestamp (seconds) when withdrawals become available
    constructor(uint256 _unlockTime) {
        require(
            _unlockTime > block.timestamp,
            "Unlock time must be in the future"
        );
        owner = msg.sender;
        unlockTime = _unlockTime;

        // Optionally: owner starts on the allowlist
        isAllowlisted[msg.sender] = true;
        emit AllowlistUpdated(msg.sender, true);
    }

    // --- Admin / Allowlist management ---

    /// @notice Add an address to the allowlist
    function addToAllowlist(address user) external onlyOwner {
        require(!isAllowlisted[user], "Already allowlisted");
        isAllowlisted[user] = true;
        emit AllowlistUpdated(user, true);
    }

    /// @notice Remove an address from the allowlist
    function removeFromAllowlist(address user) external onlyOwner {
        require(isAllowlisted[user], "Not allowlisted");
        isAllowlisted[user] = false;
        emit AllowlistUpdated(user, false);
    }

    // --- Deposits ---

    /// @notice Deposit ETH into your own balance (only if allowlisted)
    function deposit() external payable onlyAllowlisted {
        require(msg.value > 0, "No value sent");
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Allow plain ETH transfers to the contract for allowlisted addresses
    receive() external payable {
        require(isAllowlisted[msg.sender], "Not allowlisted");
        require(msg.value > 0, "No value sent");
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    // --- Withdrawals ---

    /// @notice Withdraw your full balance after unlockTime
    function withdraw() external onlyAllowlisted {
        require(block.timestamp >= unlockTime, "Too early to withdraw");

        uint256 amount = balances[msg.sender];
        require(amount > 0, "Nothing to withdraw");

        // Effects
        balances[msg.sender] = 0;

        // Interaction
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "ETH transfer failed");

        emit Withdrawn(msg.sender, amount);
    }

    // --- View helpers ---

    /// @notice Returns seconds remaining until unlock (0 if already unlocked)
    function timeRemaining() external view returns (uint256) {
        if (block.timestamp >= unlockTime) {
            return 0;
        }
        return unlockTime - block.timestamp;
    }

    /// @notice Returns the total ETH held by the contract
    function totalBalance() external view returns (uint256) {
        return address(this).balance;
    }
}

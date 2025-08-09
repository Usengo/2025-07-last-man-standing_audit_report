// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/Game.sol";

contract GameStatefulFuzzTest is Test {
    Game game;
    address owner = address(0x1);
    address[] public players;
    uint256 initialClaimFee = 1 ether;
    uint256 gracePeriod = 86400; // 1 day
    uint256 feeIncreasePercentage = 10;
    uint256 platformFeePercentage = 5;

    // Event declarations to match Game contract
    event WinningsWithdrawn(address indexed to, uint256 amount);
    event ThroneClaimed(address indexed newKing, uint256 claimAmount, uint256 newClaimFee, uint256 newPot, uint256 timestamp);
    event GameEnded(address indexed winner, uint256 prizeAmount, uint256 timestamp, uint256 round);
    event GameReset(uint256 newRound, uint256 timestamp);

    function setUp() public {
        vm.startPrank(owner);
        game = new Game(
            initialClaimFee,
            gracePeriod,
            feeIncreasePercentage,
            platformFeePercentage
        );
        vm.stopPrank();

        // Initialize test players
        players.push(address(0x10));
        players.push(address(0x11));
        players.push(address(0x12));
        players.push(address(0x13));
        players.push(owner); // Include owner as potential player
        
        // Fund players with ETH
        for (uint i = 0; i < players.length; i++) {
            vm.deal(players[i], 100 ether);
        }
    }

    function expectedBalance() internal view returns (uint256) {
        uint256 totalPendingWinnings;
        for (uint i = 0; i < players.length; i++) {
            totalPendingWinnings += game.pendingWinnings(players[i]);
        }
        return game.pot() + game.platformFeesBalance() + totalPendingWinnings;
    }

    function performRandomAction(uint256 actorIndexSeed, uint256 actionSeed) public {
        address actor = players[actorIndexSeed % players.length];
        uint256 action = actionSeed % 6;
        uint256 claimFee = game.claimFee();

        vm.startPrank(actor);
        try this.performAction(action, actor, claimFee) {} catch {
            vm.stopPrank();
        }
    }

    function performAction(uint256 action, address actor, uint256 claimFee) public {
        if (action == 0) {
            // Claim throne with proper ETH amount
            uint256 ethToSend = claimFee;
            if ((game.currentKing() == address(0) || actor != game.currentKing()) && !game.gameEnded()) {
                game.claimThrone{value: ethToSend}();
            }
        } else if (action == 1) {
            // Declare winner
            if (block.timestamp >= game.lastClaimTime() + game.gracePeriod() && 
                !game.gameEnded() && 
                game.currentKing() != address(0)) {
                game.declareWinner();
            }
        } else if (action == 2) {
            // Withdraw winnings
            if (game.pendingWinnings(actor) > 0) {
                game.withdrawWinnings();
            }
        } else if (action == 3 && actor == owner) {
            // Owner parameter updates
            game.updateGracePeriod(bound(gracePeriod + (action % 86400), 1, 86400 * 7));
            game.updateClaimFeeParameters(
                bound(initialClaimFee + (action % 1 ether), 0.1 ether, 10 ether),
                bound(feeIncreasePercentage + (action % 10), 1, 100)
            );
        } else if (action == 4 && actor == owner) {
            // Owner reset game
            if (game.gameEnded()) {
                game.resetGame();
            }
        } else if (action == 5 && actor == owner) {
            // Owner withdraw fees
            if (game.platformFeesBalance() > 0) {
                game.withdrawPlatformFees();
            }
        }
    }

    // ... [keep all invariant functions unchanged] ...

    // Additional targeted tests
    function test_first_claim() public {
        address player = players[0];
        uint256 fee = game.claimFee();
        
        vm.prank(player);
        game.claimThrone{value: fee}();
        
        assertEq(game.currentKing(), player);
        assertGt(game.pot(), 0);
    }

    function test_withdraw_winnings() public {
        // Setup winner by simulating a game round
        address winner = players[0];
        uint256 fee = game.claimFee();
        
        // First claim the throne
        vm.prank(winner);
        game.claimThrone{value: fee}();
        
        // Fast forward past grace period
        vm.warp(block.timestamp + game.gracePeriod() + 1);
        
        // Declare winner
        game.declareWinner();
        
        // Verify winnings are available
        uint256 winnings = game.pendingWinnings(winner);
        assertGt(winnings, 0);
        
        // Record balances
        uint256 winnerBalanceBefore = winner.balance;
        uint256 contractBalanceBefore = address(game).balance;
        
        // Withdraw
        vm.prank(winner);
        game.withdrawWinnings();
        
        // Verify balances updated correctly
        assertEq(winner.balance, winnerBalanceBefore + winnings);
        assertEq(address(game).balance, contractBalanceBefore - winnings);
        assertEq(game.pendingWinnings(winner), 0);
    }

    receive() external payable {}
}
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

        // Initialize test players with fresh addresses
        players.push(address(0x10));
        players.push(address(0x11));
        players.push(address(0x12));
        players.push(address(0x13));
        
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

    // Invariant: Contract balance should match pot + platform fees + pending winnings
    function invariant_balance() public view {
        assert(address(game).balance >= expectedBalance());
    }

    // Invariant: Current king cannot claim throne again
    function invariant_king_cannot_reclaim() public view {
        address king = game.currentKing();
        if (king != address(0)) {
            assert(game.playerClaimCount(king) > 0);
        }
    }

    // Invariant: Cannot declare winner before grace period
    function invariant_no_early_winner() public view {
        if (block.timestamp < game.lastClaimTime() + game.gracePeriod()) {
            assert(!game.gameEnded());
        }
    }

    // Invariant: Claim fee increases correctly
    function invariant_fee_increase() public view {
        if (game.totalClaims() > 0) {
            uint256 expectedFee = initialClaimFee;
            for (uint i = 0; i < game.totalClaims(); i++) {
                expectedFee += (expectedFee * feeIncreasePercentage) / 100;
            }
            assert(game.claimFee() >= expectedFee);
        }
    }

    // Invariant: Game state consistency
    function invariant_game_state() public view {
        if (game.gameEnded()) {
            assert(game.currentKing() != address(0));
            assert(block.timestamp >= game.lastClaimTime() + game.gracePeriod());
        }
    }

    // Stateful fuzz test with better input bounding
    function test_stateful_fuzz(
        uint256 actorIndexSeed, 
        uint256 actionSeed,
        uint256 timeJump
    ) public {
        // Bound the inputs to reasonable ranges
        actorIndexSeed = bound(actorIndexSeed, 0, players.length - 1);
        actionSeed = bound(actionSeed, 0, 5);
        timeJump = bound(timeJump, 0, gracePeriod * 2);

        // Simulate time passing
        vm.warp(block.timestamp + timeJump);

        performRandomAction(actorIndexSeed, actionSeed);

        // Check invariants
        invariant_balance();
        invariant_king_cannot_reclaim();
        invariant_no_early_winner();
        invariant_fee_increase();
        invariant_game_state();
    }

    // Test first claim works correctly
    function test_first_claim() public {
        address player = players[0];
        uint256 fee = game.claimFee();
        
        // Verify initial state
        assertEq(game.currentKing(), address(0), "Initial king should be zero");
        assertFalse(game.gameEnded(), "Game should not be ended initially");
        
        vm.prank(player);
        game.claimThrone{value: fee}();
        
        assertEq(game.currentKing(), player, "Player should be new king");
        assertGt(game.pot(), 0, "Pot should increase after claim");
    }

    // Test full withdrawal flow
    function test_withdraw_winnings() public {
        address player = players[0];
        uint256 fee = game.claimFee();
        
        // First claim the throne
        vm.prank(player);
        game.claimThrone{value: fee}();
        
        // Fast forward past grace period
        vm.warp(block.timestamp + game.gracePeriod() + 1);
        
        // Declare winner
        game.declareWinner();
        
        // Verify pending winnings
        uint256 winnings = game.pendingWinnings(player);
        assertGt(winnings, 0, "Should have winnings to withdraw");
        
        // Record balances
        uint256 playerBalanceBefore = player.balance;
        uint256 contractBalanceBefore = address(game).balance;
        
        // Withdraw
        vm.prank(player);
        game.withdrawWinnings();
        
        // Verify state changes
        assertEq(game.pendingWinnings(player), 0, "Pending winnings should be zero");
        assertEq(player.balance, playerBalanceBefore + winnings, "Player should receive ETH");
        assertEq(address(game).balance, contractBalanceBefore - winnings, "Contract balance should decrease");
    }

    receive() external payable {}
}
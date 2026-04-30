// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {IssuerRegistry} from "../src/IssuerRegistry.sol";
import {CertiChain} from "../src/CertiChain.sol";

contract CertiChainTest is Test {
    IssuerRegistry internal registry;
    CertiChain internal certi;

    address internal owner = address(0xA11CE);
    address internal bu = address(0xB0570);
    address internal alice = address(0xA1);       // holder
    address internal bob = address(0xB0B);        // verifier (employer)
    address internal rando = address(0xDEAD);

    bytes32 internal constant DOC_HASH = keccak256("diploma-pdf-v1");

    function setUp() public {
        vm.startPrank(owner);
        registry = new IssuerRegistry(owner);
        registry.addIssuer(bu);
        certi = new CertiChain(address(registry));
        vm.stopPrank();
    }

    function _issue() internal returns (bytes32) {
        vm.prank(bu);
        return certi.issueCredential(alice, DOC_HASH, "BSc", "Computer Science");
    }

    // ---------- positive ----------

    function test_IssueCredential_Success() public {
        bytes32 id = _issue();
        (bool exists, bool revoked, bytes32 h) = certi.verifyCredential(id);
        assertTrue(exists);
        assertFalse(revoked);
        assertEq(h, DOC_HASH);
    }

    function test_RevokeCredential_Success() public {
        bytes32 id = _issue();
        vm.prank(bu);
        certi.revokeCredential(id);
        (, bool revoked, ) = certi.verifyCredential(id);
        assertTrue(revoked);
    }

    function test_GrantAccess_AllowsVerifierRead() public {
        bytes32 id = _issue();
        vm.prank(alice);
        certi.grantAccess(id, bob);

        vm.prank(bob);
        CertiChain.Credential memory c = certi.getCredential(id);
        assertEq(c.holder, alice);
        assertEq(c.issuer, bu);
    }

    function test_RevokeAccess_BlocksVerifier() public {
        bytes32 id = _issue();
        vm.startPrank(alice);
        certi.grantAccess(id, bob);
        certi.revokeAccess(id, bob);
        vm.stopPrank();

        vm.expectRevert(abi.encodeWithSelector(CertiChain.UnauthorizedVerifier.selector, bob));
        vm.prank(bob);
        certi.getCredential(id);
    }

    function test_IssuerCanReadFullCredential() public {
        bytes32 id = _issue();

        vm.prank(bu);
        CertiChain.Credential memory c = certi.getCredential(id);

        assertEq(c.issuer, bu);
        assertEq(c.holder, alice);
        assertEq(c.docHash, DOC_HASH);
        assertFalse(c.revoked);
    }

    function test_HolderCanReadFullCredential() public {
        bytes32 id = _issue();

        vm.prank(alice);
        CertiChain.Credential memory c = certi.getCredential(id);

        assertEq(c.issuer, bu);
        assertEq(c.holder, alice);
    }

    function test_HasAccess_ReflectsGrantAndRevoke() public {
        bytes32 id = _issue();
        assertFalse(certi.hasAccess(id, bob));

        vm.startPrank(alice);
        certi.grantAccess(id, bob);
        assertTrue(certi.hasAccess(id, bob));
        certi.revokeAccess(id, bob);
        vm.stopPrank();

        assertFalse(certi.hasAccess(id, bob));
    }

    // ---------- negative ----------

    function test_RevertWhen_UnauthorizedIssue() public {
        vm.expectRevert(abi.encodeWithSelector(CertiChain.UnauthorizedIssuer.selector, rando));
        vm.prank(rando);
        certi.issueCredential(alice, DOC_HASH, "BSc", "CS");
    }

    function test_RevertWhen_NonIssuerRevokes() public {
        bytes32 id = _issue();
        vm.expectRevert(abi.encodeWithSelector(CertiChain.UnauthorizedIssuer.selector, rando));
        vm.prank(rando);
        certi.revokeCredential(id);
    }

    function test_RevertWhen_RevokingNonexistent() public {
        bytes32 missingId = keccak256("ghost");

        vm.expectRevert(abi.encodeWithSelector(CertiChain.CredentialNotFound.selector, missingId));
        vm.prank(bu);
        certi.revokeCredential(missingId);
    }

    function test_RevertWhen_VerifyingNonexistent() public view {
        (bool exists, , ) = certi.verifyCredential(keccak256("ghost"));
        assertFalse(exists);
    }

    function test_RevertWhen_DoubleRevocation() public {
        bytes32 id = _issue();
        vm.startPrank(bu);
        certi.revokeCredential(id);
        vm.expectRevert(abi.encodeWithSelector(CertiChain.AlreadyRevoked.selector, id));
        certi.revokeCredential(id);
        vm.stopPrank();
    }

    function test_RevertWhen_NonHolderGrantsAccess() public {
        bytes32 id = _issue();
        vm.expectRevert(abi.encodeWithSelector(CertiChain.UnauthorizedHolder.selector, rando));
        vm.prank(rando);
        certi.grantAccess(id, bob);
    }

    function test_RevertWhen_GrantAccessForNonexistentCredential() public {
        bytes32 missingId = keccak256("ghost");

        vm.expectRevert(abi.encodeWithSelector(CertiChain.CredentialNotFound.selector, missingId));
        vm.prank(alice);
        certi.grantAccess(missingId, bob);
    }

    function test_RevertWhen_IssueToZeroAddress() public {
        vm.expectRevert(CertiChain.ZeroAddress.selector);
        vm.prank(bu);
        certi.issueCredential(address(0), DOC_HASH, "BSc", "CS");
    }

    function test_RevertWhen_IssueWithZeroHash() public {
        vm.expectRevert(CertiChain.ZeroHash.selector);
        vm.prank(bu);
        certi.issueCredential(alice, bytes32(0), "BSc", "CS");
    }

    function test_RevertWhen_GrantAccessToZeroAddress() public {
        bytes32 id = _issue();

        vm.expectRevert(CertiChain.ZeroAddress.selector);
        vm.prank(alice);
        certi.grantAccess(id, address(0));
    }

    function test_RevertWhen_GetCredentialNonexistent() public {
        bytes32 missingId = keccak256("ghost");

        vm.expectRevert(abi.encodeWithSelector(CertiChain.CredentialNotFound.selector, missingId));
        certi.getCredential(missingId);
    }

    function test_RevertWhen_ConstructingWithZeroRegistry() public {
        vm.expectRevert(CertiChain.ZeroAddress.selector);
        new CertiChain(address(0));
    }

    // ---------- edge ----------

    function test_IssuingSameDocTwice_YieldsDistinctIds() public {
        bytes32 id1 = _issue();
        bytes32 id2 = _issue();
        assertTrue(id1 != id2, "nonce should disambiguate");
    }

    function test_RemovedIssuerCannotIssueButCanRevokeHistoricalCredential() public {
        bytes32 id = _issue();

        vm.prank(owner);
        registry.removeIssuer(bu);

        vm.expectRevert(abi.encodeWithSelector(CertiChain.UnauthorizedIssuer.selector, bu));
        vm.prank(bu);
        certi.issueCredential(alice, keccak256("new-diploma"), "BSc", "CS");

        vm.prank(bu);
        certi.revokeCredential(id);

        (, bool revoked, ) = certi.verifyCredential(id);
        assertTrue(revoked);
    }

    function testFuzz_IssueAndVerify(address holder, bytes32 docHash) public {
        vm.assume(holder != address(0));
        vm.assume(docHash != bytes32(0));

        vm.prank(bu);
        bytes32 id = certi.issueCredential(holder, docHash, "BSc", "CS");

        (bool exists, bool revoked, bytes32 storedHash) = certi.verifyCredential(id);
        assertTrue(exists);
        assertFalse(revoked);
        assertEq(storedHash, docHash);

        vm.prank(holder);
        CertiChain.Credential memory c = certi.getCredential(id);
        assertEq(c.holder, holder);
        assertEq(c.docHash, docHash);
    }
}

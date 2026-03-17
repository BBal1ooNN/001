// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;
contract BusinessContract {
    address public partyA;
    address public partyB;
    address public financeOfficerA;
    address public financeOfficerB;
    bytes32 public contractHash;
    bool public contractSignedByA;
    bool public contractSignedByB;
    enum Status { Created, Signed, InProgress, Completed }
    Status public status;
    bytes32 public accountingVoucherHash;
    bytes32 public paymentVoucherHash;
    bytes32 public invoiceHash;
    bytes32 public bankReceiptHash;
    bytes32 public deliveryNoteHash;
    bytes32 public finalAccountingHash;
    bytes public finalSignature;
    address public finalSigner;
    event ContractSigned(address indexed signer, bytes32 contractHash);
    event VoucherUploaded(string indexed voucherType, bytes32 hash, address indexed uploader);
    event PaymentMade(address indexed from, address indexed to, uint256 amount, bytes32 paymentHash);
    event AccountingFinalized(bytes32 finalHash, address indexed signer);
    modifier onlyParty() {
            require(msg.sender == partyA || msg.sender == partyB, "Only party A or B");
            _;
        }
    constructor(address _partyA, address _partyB, address _financeA, address _financeB) {
        require(_partyA != address(0) && _partyB != address(0), "Invalid party address");
        require(_financeA != address(0) && _financeB != address(0), "Invalid finance officer address");
        partyA = _partyA;
        partyB = _partyB;
        financeOfficerA = _financeA;
        financeOfficerB = _financeB;
        status = Status.Created;
    }
   function uploadVoucher(string calldata _type, bytes32 _hash) external ContractSigned {
        require(msg.sender == partyA || msg.sender == partyB || msg.sender == financeOfficerA || msg.sender == financeOfficerB, "Not authorized");
        require(_hash != bytes32(0), "Hash cannot be zero");
           if (keccak256(abi.encodePacked(_type)) == keccak256(abi.encodePacked("accounting"))) {
            accountingVoucherHash = _hash;
        } else if (keccak256(abi.encodePacked(_type)) == keccak256(abi.encodePacked("invoice"))) {
            invoiceHash = _hash;
        } else if (keccak256(abi.encodePacked(_type)) == keccak256(abi.encodePacked("bankReceipt"))) {
            bankReceiptHash = _hash;
        } else if (keccak256(abi.encodePacked(_type)) == keccak256(abi.encodePacked("deliveryNote"))) {
            deliveryNoteHash = _hash;
        } else {
            revert("Invalid voucher type");
        }

        emit VoucherUploaded(_type, _hash, msg.sender);
    }
    function pay(address payable _to) external payable contractSigned {
        require(msg.sender == partyA || msg.sender == partyB, "Only party can pay");
        require(_to == partyA || _to == partyB, "Receiver must be party A or B");
        require(msg.value > 0, "Payment amount must be > 0");
        require(paymentVoucherHash == bytes32(0), "Payment already made"); // 假设只有一次支付
        _to.transfer(msg.value);
        paymentVoucherHash = keccak256(
            abi.encodePacked(msg.sender, _to, msg.value, block.timestamp, "payment")
        );

        emit PaymentMade(msg.sender, _to, msg.value, paymentVoucherHash);
        emit VoucherUploaded("payment", paymentVoucherHash, msg.sender);
    }
    function prepareFinalHash() public view onlyFinanceOfficer returns (bytes32) {
        require(status == Status.Signed || status == Status.InProgress, "Invalid status");
        require(contractHash != bytes32(0), "Contract hash missing");
        require(accountingVoucherHash != bytes32(0), "Accounting voucher missing");
        require(paymentVoucherHash != bytes32(0), "Payment voucher missing");
        require(invoiceHash != bytes32(0), "Invoice missing");
        require(bankReceiptHash != bytes32(0), "Bank receipt missing");
        require(deliveryNoteHash != bytes32(0), "Delivery note missing");
        return keccak256(
            abi.encodePacked(
                contractHash,
                accountingVoucherHash,
                paymentVoucherHash,
                invoiceHash,
                bankReceiptHash,
                deliveryNoteHash
            )
        );
    }
    function finalizeAccounting(bytes calldata signature) external onlyFinanceOfficer {
        require(finalAccountingHash == bytes32(0), "Already finalized");
        bytes32 finalHash = prepareFinalHash();
        address signer = recoverSigner(finalHash, signature);
        require(signer == financeOfficerA || signer == financeOfficerB, "Invalid signature");

        finalAccountingHash = finalHash;
        finalSignature = signature;
        finalSigner = signer;
        status = Status.Completed;

        emit AccountingFinalized(finalHash, signer);
    }
    function recoverSigner(bytes32 _hash, bytes calldata _signature) internal pure returns (address) {
        require(_signature.length == 65, "Invalid signature length");
        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly {
            r := calldataload(_signature.offset)
            s := calldataload(add(_signature.offset, 32))
            v := byte(0, calldataload(add(_signature.offset, 64)))
        }
        bytes32 prefixedHash = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", _hash));
        return ecrecover(prefixedHash, v, r, s);
    }
    function getStatus() external view returns (Status) {
        return status;
    }
    function allVouchersUploaded() external view returns (bool) {
        return contractHash != bytes32(0) &&
               accountingVoucherHash != bytes32(0) &&
               paymentVoucherHash != bytes32(0) &&
               invoiceHash != bytes32(0) &&
               bankReceiptHash != bytes32(0) &&
               deliveryNoteHash != bytes32(0);
    }
}
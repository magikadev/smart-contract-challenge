pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  mapping(address => mapping(address => uint256)) private _allowances;

  address[] private _holders;
  mapping(address => uint256) private _holderIndexPlusOne; // 0 means not present

  mapping(address => uint256) private _withdrawableDividends;

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    _transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    _allowances[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    _allowances[from][msg.sender] = _allowances[from][msg.sender].sub(value, "insufficient allowance");
    _transfer(from, to, value);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "no ether supplied");

    uint256 oldBal = balanceOf[msg.sender];
    uint256 newBal = oldBal.add(msg.value);

    balanceOf[msg.sender] = newBal;
    totalSupply = totalSupply.add(msg.value);

    _updateHolder(msg.sender, oldBal, newBal);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "no balance to burn");

    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);

    _updateHolder(msg.sender, amount, 0);

    (bool ok, ) = dest.call{ value: amount }("");
    require(ok, "eth transfer failed");
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return _holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > _holders.length) {
      return address(0);
    }
    return _holders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "no ether supplied");
    require(totalSupply > 0, "no token supply");

    for (uint256 i = 0; i < _holders.length; i = i.add(1)) {
      address h = _holders[i];
      uint256 payout = msg.value.mul(balanceOf[h]).div(totalSupply);
      if (payout > 0) {
        _withdrawableDividends[h] = _withdrawableDividends[h].add(payout);
      }
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _withdrawableDividends[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = _withdrawableDividends[msg.sender];
    require(amount > 0, "no dividend");

    _withdrawableDividends[msg.sender] = 0;

    (bool ok, ) = dest.call{ value: amount }("");
    require(ok, "eth transfer failed");
  }

  function _transfer(address from, address to, uint256 value) internal {
    require(to != address(0), "invalid recipient");

    if (value == 0 || from == to) {
      return;
    }

    uint256 fromOld = balanceOf[from];
    uint256 toOld = balanceOf[to];

    balanceOf[from] = fromOld.sub(value, "insufficient balance");
    balanceOf[to] = toOld.add(value);

    _updateHolder(from, fromOld, balanceOf[from]);
    _updateHolder(to, toOld, balanceOf[to]);
  }

  function _updateHolder(address holder, uint256 oldBal, uint256 newBal) internal {
    if (oldBal == 0 && newBal > 0) {
      _addHolder(holder);
    } else if (oldBal > 0 && newBal == 0) {
      _removeHolder(holder);
    }
  }

  function _addHolder(address holder) internal {
    if (_holderIndexPlusOne[holder] != 0) {
      return;
    }
    _holders.push(holder);
    _holderIndexPlusOne[holder] = _holders.length;
  }

  function _removeHolder(address holder) internal {
    uint256 idxPlusOne = _holderIndexPlusOne[holder];
    if (idxPlusOne == 0) {
      return;
    }

    uint256 idx = idxPlusOne.sub(1);
    uint256 lastIdx = _holders.length.sub(1);

    if (idx != lastIdx) {
      address lastHolder = _holders[lastIdx];
      _holders[idx] = lastHolder;
      _holderIndexPlusOne[lastHolder] = idx.add(1);
    }

    _holders.pop();
    _holderIndexPlusOne[holder] = 0;
  }
}
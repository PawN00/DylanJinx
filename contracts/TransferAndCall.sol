// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
interface ITokenRecipient{
    function onTransferReceived(address sender,uint256 amount) external returns(bool);
}

contract Pausable{
    address public owner;
    bool private _paused;
    event Paused(address account);
    event Unpaused(address account);
    //只有合约部署者才可以操作
    modifier Onlyowner(){
        require(msg.sender == owner,"Not owner");
        _;
        }

    modifier whenNotPaused(){
        require(!_paused,"Paused");
        _;
    }

    modifier WhenPaused(){
        require(_paused,"Not Paused");
        _;
    }

    constructor(){
        owner = msg.sender;
        _paused = false;//默认紧急暂停不触发
    }

    function paused() public view returns(bool){
        return _paused;//查看是否触发紧急暂停
    }
    
    function pause()public Onlyowner whenNotPaused { 
        _paused = true;
        emit Paused(msg.sender);

    }

    function unpaused() public Onlyowner WhenPaused{
        _paused = false;
        emit Unpaused(msg.sender);
    }

}

contract SmartToken{
    string public name;
    string public symbol;
    uint8 public decimals;
    uint256 public totalSupply;
    mapping(address => uint256) private _balances;//余额
    mapping(address => mapping(address => uint256)) private _allowances;//对应代币地址余额

    address public owner;

    event Transfer(address indexed from , address indexed to , uint256 value); //Transfer转账交易
    event Approval(address indexed owner,address indexed spender,uint256 value);//Approval接受ERC20事件
    event TransferAndcall(address indexed from ,address indexed to ,uint256 value);//TransferAndCall机制

    modifier Onlyowner(){
        require(msg.sender == owner,"Not Owner");
        _;
    }
    //构造函数初始化
    constructor(string memory _name,string memory _symbol){
        name = _name;
        symbol = _symbol;
        decimals = 18;
        owner = msg.sender;
        uint256 initialSupply =1000000 *(10 ** uint256(decimals));
        totalSupply =initialSupply;
        _balances[msg.sender] = initialSupply;
        emit Transfer(address(0),msg.sender,initialSupply);
    }
    
    //查询账户余额
    function balanceOf(address account) public view returns(uint256){
        return _balances[account];
    }
    //转账交易
    function transfer(address to ,uint256 amount) public returns(bool){
        _transfer(msg.sender,to,amount);
        return true;
    } 
    //transferAndCall机制实现
    function transferAndCall(address to ,uint256 amount) public returns(bool){
        _transfer(msg.sender,to,amount);
        emit TransferAndcall(msg.sender,to,amount);
        //判断接受地址是否为合约，如果地址是合约才回调
        if(!isContract(to)){
            try ITokenRecipient(to).onTransferReceived(msg.sender,amount) returns(bool success ){//如果是就转账
                require(success,"callback failed");
            }catch  {
                 revert("callback execution failed");//不是显示转账失败
            }
               
        }
        return true;
    }
    //只允许在内部调用（安全措施）
    function _transfer(address from,address to,uint256 amount)internal{
        require(from != address(0),"Transfer from zero address");
        require(to != address(0),"Transfer to zero address");
        require(_balances[from] >= amount,"Insufficient balance");
        _balances[from] -=amount;
        _balances[to] += amount;
        emit  Transfer(from,to,amount);
    }
    //授权函数
    function approve(address spender,uint256 amount) public  returns(bool){
        _allowances[msg.sender][spender]= amount;
        emit Approval(msg.sender,spender,amount);
        return true;
    }
    //查询授权余额
    function allowance(address ownerAddress, address spender) public view returns(uint256) {
        return _allowances[ownerAddress][spender];
    }

    //授权账户中转出代币
    function transferFrom(address from,address to, uint256 amount) public returns(bool){
        require(_allowances[from][msg.sender] >= amount ,"Allowance exceeded");//判断授权余额
        _allowances[from][msg.sender] -=amount;//先减去余额再进行转账
        _transfer(from,to,amount);
        return true;
    }
    //铸造新代币，只允许部署者使用
    function mint(address to,uint256 amount)public Onlyowner {
        require(to!=address(0),"Mint to zero address");
        totalSupply += amount ;
        _balances[to]  += amount;
        emit  Transfer(address(0),to, amount);
    }
    //销毁代币
    function burn(uint256 amount) public {
        require(_balances[msg.sender] >= amount, "Insufficient balance");
        
        _balances[msg.sender] -= amount;
        totalSupply -= amount;
        
        emit Transfer(msg.sender, address(0), amount);
    }

    function isContract(address addr)internal view returns(bool){
        uint256 size;
        assembly {//汇编代码块
            size := extcodesize(addr)//直接获取地址的代码大小
        }
        return size >0;
    }

}

contract EtherBank is Pausable,ITokenRecipient{
    struct DepositRecord{
        uint256 amount;
        uint256 timestamp;
        bool exists;
    }
    mapping(address => DepositRecord) public deposits;
    uint256 public totalDeposits;
    uint256 public constant INTERST_RATE_PRE_DAY =0.001 ether;
    uint256 public constant SECONDS_PRE_DAY =86400;
    SmartToken public token;
    event Deposited(address indexed user,uint256 amount, uint256 timestamp);
    event Withdraw(address indexed user,uint256 principa,uint256 interest,uint256 timestamp);
    event EmergencyWithdrawn(address indexed admin,uint256 amount);

    constructor() Pausable(){
        totalDeposits =0;
    }

    //接受以太币
    receive() external payable whenNotPaused{
        deposit();
    }

    function deposit() public payable whenNotPaused{
        require(msg.value>0,"Deposit amount must be >0");
        
        DepositRecord storage record =deposits[msg.sender];

        if(record.exists){
            uint256 interest = calculateInterest(msg.sender);
            if(interest >0){
                record.amount += interest;
            }
            record.amount += msg.value ;
            record.timestamp = block.timestamp;
        }else{
            deposits[msg.sender] = DepositRecord({
                amount: msg.value,
                timestamp : block.timestamp,
                exists:true
            });
        }
        totalDeposits += msg.value;
        emit Deposited(msg.sender,msg.value,block.timestamp);

    }

    function onTransferReceived(address sender,uint256 amount) external returns(bool){
        require(msg.sender == address(token),"Invalid token");//检查代币是不是有效代币合约
        DepositRecord storage record =deposits[sender];
        if(record.exists){
            uint256 interest = calculateInterest(msg.sender);
            if(interest > 0){//检查是否有利息
                record.amount += interest;
            }
            record.amount +=amount;
            record.timestamp += block.timestamp;
        }else{
            deposits[sender] =DepositRecord({
                amount: amount,
                timestamp: block.timestamp,
                exists:true
            });
        }
        totalDeposits += amount;
        emit Deposited(sender, amount, block.timestamp);

        return true;

    }
    //提款函数，自动计算利息
    function withdraw()public whenNotPaused{
        DepositRecord storage record = deposits[msg.sender];
        require(record.exists,"No deposit found");
        require(record.amount>0,"Zero balance");

        uint256 principal =record.amount;
        uint256 interest = calculateInterest(msg.sender);
        uint256 total =principal + interest;
        //更新状态
        record.amount =0;
        record.timestamp = block.timestamp;
        totalDeposits -= principal;

        (bool success,) =msg.sender.call{value: total}("");
        require(success,"Transfer failed");
        emit Withdraw(msg.sender, principal, interest, block.timestamp); 
    }


    //仅提取利息，保留本金
    function withdrawInterest() public whenNotPaused{
        DepositRecord storage record = deposits[msg.sender];
        require(record.exists,"No deposit found");
        uint256 interest =calculateInterest(msg.sender);
        require(interest>0,"No Interest available");

        record.timestamp = block.timestamp;
        (bool success,) = msg.sender.call{value: interest}("");
        require(success,"Transfer Failed");
    
    }
    //计算利息
    function calculateInterest(address addr)public view whenNotPaused returns(uint256){
        DepositRecord storage record = deposits[msg.sender];
        if(!record.exists || record.amount == 0){
            return 0;
        }   

        uint256 timeElapsed =block.timestamp -record.timestamp;
        uint256 daysElapsed = timeElapsed / SECONDS_PRE_DAY;
        if(daysElapsed ==0){
            return 0;
        }
        // 利息 = 本金 × 日利率 × 天数
        uint256 interest =(record.amount * INTERST_RATE_PRE_DAY * daysElapsed)/ 1 ether;
        return interest;
    }


    //获取用户总余额（本金+利息）
    function getBalance(address user) public view returns(uint256){
        DepositRecord memory record = deposits[msg.sender];
        if(!record.exists){
            return 0;
        }
        uint256 interest = calculateInterest(msg.sender);
        return record.amount + interest;
    }
    //紧急提取所有资金（仅管理员）
    function emergencyWithdrawn() public Onlyowner WhenPaused{
        uint256 balance =address(this).balance;
        require(balance > 0 ,"No funds to withdraw");

        (bool success,) = owner.call{value: balance}("");
        require(success,"Transfer Failed");
        emit EmergencyWithdrawn(owner, balance);
    }

    function setToken(address tokenAddress) public Onlyowner{
        token = SmartToken(tokenAddress);
    }

}

contract TokenBank is EtherBank {
    // 存储代币余额
    mapping(address => mapping(address => DepositRecord)) public tokenDeposits;
    mapping(address => uint256) public tokenTotalDeposits;
    
    event TokenDeposited(address indexed user, address indexed token, uint256 amount, uint256 timestamp);
    event TokenWithdrawn(address indexed user, address indexed token, uint256 principal, uint256 interest, uint256 timestamp);
    
    // 存款代币
function depositToken(address tokenAddress, uint256 amount) public whenNotPaused {
    require(tokenAddress != address(0), "Invalid token address");
    require(amount > 0, "Deposit amount must be > 0");
    
    SmartToken token = SmartToken(tokenAddress);
    
    // 转移代币到银行
    require(token.transferFrom(msg.sender, address(this), amount), "Token transfer failed");
    
    DepositRecord storage record = tokenDeposits[tokenAddress][msg.sender];
    
    if (record.exists) {
        uint256 interest = calculateTokenInterest(tokenAddress, msg.sender);
        if (interest > 0) {
            record.amount += interest;
        }
        record.amount += amount;
        record.timestamp = block.timestamp;
    } else {
        tokenDeposits[tokenAddress][msg.sender] = DepositRecord({
            amount: amount,
            timestamp: block.timestamp,
            exists: true
        });
    }
    
    tokenTotalDeposits[tokenAddress] += amount;
    emit TokenDeposited(msg.sender, tokenAddress, amount, block.timestamp);
}
    
    // 提取代币
    function withdrawToken(address tokenAddress) public whenNotPaused {
        require(tokenAddress != address(0), "Invalid token address");
        
        DepositRecord storage record = tokenDeposits[tokenAddress][msg.sender];
        require(record.exists, "No deposit found");
        require(record.amount > 0, "Zero balance");
        
        SmartToken token = SmartToken(tokenAddress);
        
        uint256 principal = record.amount;
        uint256 interest = calculateTokenInterest(tokenAddress, msg.sender);
        uint256 total = principal + interest;
        
        // 更新状态
        record.amount = 0;
        record.timestamp = block.timestamp;
        tokenTotalDeposits[tokenAddress] -= principal;
        
        // 转移代币给用户
        require(token.transfer(msg.sender, total), "Token transfer failed");
        
        emit TokenWithdrawn(msg.sender, tokenAddress, principal, interest, block.timestamp);
    }
    
    // 计算代币利息
    function calculateTokenInterest(address tokenAddress, address user) public view returns (uint256) {
        DepositRecord memory record = tokenDeposits[tokenAddress][user];
        if (!record.exists || record.amount == 0) {
            return 0;
        }
        
        uint256 timeElapsed = block.timestamp - record.timestamp;
        uint256 daysElapsed = timeElapsed / SECONDS_PRE_DAY;
        
        if (daysElapsed == 0) {
            return 0;
        }
        
        uint256 interest = (record.amount * INTERST_RATE_PRE_DAY * daysElapsed) / 1 ether;
        
        return interest;
    }
    
    // 获取代币余额
    function getTokenBalance(address tokenAddress, address user) public view returns (uint256) {
        DepositRecord memory record = tokenDeposits[tokenAddress][user];
        if (!record.exists) {
            return 0;
        }
        
        uint256 interest = calculateTokenInterest(tokenAddress, user);
        return record.amount + interest;
    }
}


// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./IBank.sol";
//设置管理员
//通过存款映射地址
//设置事件
contract EtherBank is IBank{
    //变量初始化
    address public admin;//设置管理员
    mapping(address => uint256) public  userDeposits;//通过存款映射地址
    address[3] public Toupdatedeposits;//储存排行榜用户地址

    //事件初始化
    event  Deposited(address indexed user,uint256 amount);//获取用户账户ETH
    event  Withdrawn(address indexed  admin,uint256 amount);//管理员提取ETH
    event  Toupdatedeposit(address[3] users);//更新排行榜


    //设置管理员权限
    modifier Onlyadmin(){
        require(msg.sender == admin , "Only admin can call this function");
        _;
    }

    //设置合约部署者为合约管理员，需要初始化合约排行榜。
    constructor(){
        admin = msg.sender;
        Toupdatedeposits = [address(0),address(0),address(0)];
    }

    //deposite 函数存入ETH
    function deposit()external virtual   payable{//这里 virtual是为了之后bigBank继承

        require(msg.value >0,"deposite amount must be greater than 0");//判断存入存款的金额是否大于0
        userDeposits[msg.sender] += msg.value;//存入用户存款

        _toupdatedeposite(msg.sender);//用户存入后需要更新排行榜

        emit Deposited(msg.sender,msg.value);//发射事件
        
    }
        //用户直接转账
    receive() external  virtual payable {
        require(msg.value > 0, "Deposit amount must be greater than 0");//判断用户存入ETH是否大于0
        
    
        userDeposits[msg.sender] += msg.value;    // 更新用户存款
        

        _toupdatedeposite(msg.sender);        // 更新排行榜
        emit Deposited(msg.sender, msg.value);//释放事件
    }
    

    //更新排行榜
    function _toupdatedeposite(address _user) internal  {
        uint256 _userdeposite = userDeposits[_user];
        //如果用户已经存在前三的排行榜中
        for(uint256 i=0;i<3;i++){
            if(Toupdatedeposits[i] == _user){
                _sortTouDepositors(); //更新排行榜
                emit Toupdatedeposit(Toupdatedeposits);
                return;
            }
        } 

        //如果用户不在前三的排行榜中
        for(uint256 i=0;i<3;i++){
           address current = Toupdatedeposits[i];
           //判断是否有账户存入
           if(current==address(0) || _userdeposite > userDeposits[current]){
                for(uint256 j=2;j>i;j--){
                    Toupdatedeposits[j] = Toupdatedeposits[j-1];
                }
            Toupdatedeposits[i] = _user;
            emit  Toupdatedeposit(Toupdatedeposits);
            return;
           }
        }
    }



    //排序：排行榜内部排序
    function _sortTouDepositors() internal {
        for(uint256 i = 0; i<2 ; i++){
            for(uint256 j= 0;j<2 -i;j++){
            address addr1 = Toupdatedeposits[i];
            address addr2 = Toupdatedeposits[j+1];
                if(userDeposits[addr1] < userDeposits[addr2]){
                    Toupdatedeposits[j] = addr2;
                    Toupdatedeposits[j+1] = addr1;
            }
        }

    }
}

    //管理员从合约提取ETH
    function withdraw(uint256 _amount) external  virtual Onlyadmin{

        require(_amount<= address(this).balance,"Insufficient contract balance ");


        payable(admin).transfer(_amount);
        emit Withdrawn(admin, _amount);
    }

    //获取ETH存款
    function getContractBalance() external view returns(uint256){
        return address(this).balance;
    }
    //用户调用得到调用者的ETH
    function getUserDeposite(address _user) external  view returns(uint256){
        return userDeposits[_user];
    }
    //获取排行榜前三名用户
    function getTopDeposite() external view returns(address[3] memory){
        return Toupdatedeposits;
    }
    //获取排行榜前三名用户地址和存款
    function getDepositorWithAmount() external view returns(address[3] memory addresses,uint256[3] memory amounts){
        addresses = Toupdatedeposits;

        for(uint256 i = 0 ; i < 3; i++){
            if(addresses[i] != address(0)){
                amounts[i] = userDeposits[addresses[i]];

            }
        }
        return(addresses,amounts);

    }
    
    
    
}
using Xunit;
using AiDemo.Functions.Models;

namespace AiDemo.Tests
{
    public class ChatFunctionTests
    {
        [Fact]
        public void ChatResponse_Has_Text()
        {
            var dummy = new ChatResponse { Output = "hi" };
            Assert.Equal("hi", dummy.Output);
        }
    }
}
